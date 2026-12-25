const TARGET_BRIGHTNESS = 0.4;
const MAX_GAIN = 10;
const GAIN_EASING = 0.35;
const TOO_DARK_BELOW = 0.02;
const TOO_DARK_CLEARS_ABOVE = 0.03;
const TOO_DARK_READINGS = 8;
const FRAME_GAP_MS = 1000 / 30;
const MEASURE_GAP_MS = 250;
const SAMPLE_WIDTH = 32;
const SAMPLE_HEIGHT = 18;
const BLEND_FLOAT = 0.12;
const BLEND_BYTE = 0.25;
const FALLBACK_FILTER = "brightness(2.5)";

export const EXPOSURE_LIGHT_LEVEL = 0.7;

export const medianBrightness = (pixels: ArrayLike<number>): number => {
  const values: number[] = [];
  for (let i = 0; i + 2 < pixels.length; i += 4) {
    values.push((0.299 * (pixels[i] ?? 0) + 0.587 * (pixels[i + 1] ?? 0) + 0.114 * (pixels[i + 2] ?? 0)) / 255);
  }
  if (values.length === 0) return 0;
  values.sort((a, b) => a - b);
  return values[Math.floor(values.length / 2)] ?? 0;
};

/** Gain for `x * g / (1 + x * (g - 1))` that lands the median on the target; that curve never clips highlights. */
export const nightGain = (median: number): number => {
  if (median >= TARGET_BRIGHTNESS) return 1;
  if (median <= 0) return MAX_GAIN;
  return Math.min((TARGET_BRIGHTNESS * (1 - median)) / (median * (1 - TARGET_BRIGHTNESS)), MAX_GAIN);
};

const VERTEX = `
attribute vec2 position;
varying vec2 uv;
void main() {
  uv = position * 0.5 + 0.5;
  gl_Position = vec4(position, 0.0, 1.0);
}`;

const BLEND = `
precision highp float;
varying vec2 uv;
uniform sampler2D current;
uniform sampler2D history;
uniform vec2 texel;
uniform float blend;
void main() {
  vec3 difference = vec3(0.0);
  for (int x = -1; x <= 1; x++) {
    for (int y = -1; y <= 1; y++) {
      vec2 at = uv + vec2(float(x), float(y)) * texel;
      difference += texture2D(current, at).rgb - texture2D(history, at).rgb;
    }
  }
  float movement = smoothstep(0.015, 0.05, dot(abs(difference) / 9.0, vec3(0.299, 0.587, 0.114)));
  vec3 color = mix(texture2D(history, uv).rgb, texture2D(current, uv).rgb, mix(blend, 1.0, movement));
  gl_FragColor = vec4(color, 1.0);
}`;

const TONE = `
precision highp float;
varying vec2 uv;
uniform sampler2D frame;
uniform float gain;
void main() {
  vec3 color = texture2D(frame, uv).rgb;
  float luma = dot(color, vec3(0.299, 0.587, 0.114));
  float scale = gain / (1.0 + luma * (gain - 1.0));
  float saturation = 1.0 - 0.6 * (gain - 1.0) / ${(MAX_GAIN - 1).toFixed(1)};
  gl_FragColor = vec4(mix(vec3(luma), color, saturation) * scale, 1.0);
}`;

interface Renderer {
  draw: (video: HTMLVideoElement, gain: number) => void;
  dispose: () => void;
}

const createRenderer = (canvas: HTMLCanvasElement): Renderer | null => {
  const gl = canvas.getContext("webgl", { alpha: true, antialias: false, depth: false });
  if (!gl) return null;

  const createProgram = (fragment: string): WebGLProgram | null => {
    const program = gl.createProgram();
    const sources: Array<[number, string]> = [
      [gl.VERTEX_SHADER, VERTEX],
      [gl.FRAGMENT_SHADER, fragment],
    ];
    for (const [type, source] of sources) {
      const shader = gl.createShader(type);
      if (!shader) return null;
      gl.shaderSource(shader, source);
      gl.compileShader(shader);
      gl.attachShader(program, shader);
      gl.deleteShader(shader);
    }
    gl.bindAttribLocation(program, 0, "position");
    gl.linkProgram(program);
    return gl.getProgramParameter(program, gl.LINK_STATUS) ? program : null;
  };

  const createTexture = (): WebGLTexture => {
    const texture = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, texture);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    return texture;
  };

  const blendProgram = createProgram(BLEND);
  const toneProgram = createProgram(TONE);
  if (!blendProgram || !toneProgram) return null;

  const quad = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, quad);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);

  const current = createTexture();
  let source = { texture: createTexture(), buffer: gl.createFramebuffer() };
  let target = { texture: createTexture(), buffer: gl.createFramebuffer() };

  const allocate = (type: number): boolean =>
    [source, target].every(({ texture, buffer }) => {
      gl.bindTexture(gl.TEXTURE_2D, texture);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, canvas.width, canvas.height, 0, gl.RGBA, type, null);
      gl.bindFramebuffer(gl.FRAMEBUFFER, buffer);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0);
      return gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE;
    });

  const halfFloat = gl.getExtension("OES_texture_half_float");
  gl.getExtension("EXT_color_buffer_half_float");
  let blend = BLEND_FLOAT;
  let fresh = true;

  const resize = (width: number, height: number): void => {
    canvas.width = width;
    canvas.height = height;
    gl.viewport(0, 0, width, height);
    blend = BLEND_FLOAT;
    if (!halfFloat || !allocate(halfFloat.HALF_FLOAT_OES)) {
      blend = BLEND_BYTE;
      allocate(gl.UNSIGNED_BYTE);
    }
    fresh = true;
  };

  const bind = (unit: number, texture: WebGLTexture): void => {
    gl.activeTexture(gl.TEXTURE0 + unit);
    gl.bindTexture(gl.TEXTURE_2D, texture);
  };

  return {
    draw: (video, gain) => {
      if (canvas.width !== video.videoWidth || canvas.height !== video.videoHeight) {
        resize(video.videoWidth, video.videoHeight);
      }
      bind(0, current);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, video);
      bind(1, source.texture);
      gl.bindFramebuffer(gl.FRAMEBUFFER, target.buffer);
      gl.useProgram(blendProgram);
      gl.uniform1i(gl.getUniformLocation(blendProgram, "current"), 0);
      gl.uniform1i(gl.getUniformLocation(blendProgram, "history"), 1);
      gl.uniform2f(gl.getUniformLocation(blendProgram, "texel"), 1 / canvas.width, 1 / canvas.height);
      gl.uniform1f(gl.getUniformLocation(blendProgram, "blend"), fresh ? 1 : blend);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      fresh = false;

      bind(0, target.texture);
      gl.bindFramebuffer(gl.FRAMEBUFFER, null);
      gl.useProgram(toneProgram);
      gl.uniform1i(gl.getUniformLocation(toneProgram, "frame"), 0);
      gl.uniform1f(gl.getUniformLocation(toneProgram, "gain"), gain);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      [source, target] = [target, source];
    },
    dispose: () => {
      [current, source.texture, target.texture].forEach((texture) => gl.deleteTexture(texture));
      [source.buffer, target.buffer].forEach((buffer) => gl.deleteFramebuffer(buffer));
      gl.deleteBuffer(quad);
      gl.deleteProgram(blendProgram);
      gl.deleteProgram(toneProgram);
    },
  };
};

/**
 * Draws a brightened, denoised copy of the video on the canvas above it. Whenever that is not possible the canvas
 * hides, so the live video underneath is never covered by a stale picture.
 */
export const startNightVision = (
  video: HTMLVideoElement,
  canvas: HTMLCanvasElement,
  onTooDark: (tooDark: boolean) => void,
): (() => void) => {
  let renderer = createRenderer(canvas);
  const sampler = document.createElement("canvas");
  sampler.width = SAMPLE_WIDTH;
  sampler.height = SAMPLE_HEIGHT;
  const samples = renderer ? sampler.getContext("2d", { willReadFrequently: true }) : null;
  let frame = 0;
  let drawnAt = -Infinity;
  let measuredAt = -Infinity;
  let gain = 1;
  let darkReadings = 0;
  let tooDark = false;

  const fallBack = (): void => {
    window.cancelAnimationFrame(frame);
    renderer = null;
    canvas.style.visibility = "hidden";
    video.style.filter = FALLBACK_FILTER;
    onTooDark(false);
  };

  const measure = (context: CanvasRenderingContext2D): void => {
    context.drawImage(video, 0, 0, SAMPLE_WIDTH, SAMPLE_HEIGHT);
    const median = medianBrightness(context.getImageData(0, 0, SAMPLE_WIDTH, SAMPLE_HEIGHT).data);
    gain += (nightGain(median) - gain) * GAIN_EASING;
    darkReadings = median < TOO_DARK_BELOW ? darkReadings + 1 : 0;
    const next = tooDark ? median <= TOO_DARK_CLEARS_ABOVE : darkReadings >= TOO_DARK_READINGS;
    if (next === tooDark) return;
    tooDark = next;
    onTooDark(tooDark);
  };

  const tick = (now: number): void => {
    if (!renderer || !samples) return;
    frame = window.requestAnimationFrame(tick);
    if (now - drawnAt < FRAME_GAP_MS - 2) return;
    drawnAt = now;
    const ready = video.videoWidth > 0 && video.readyState >= HTMLMediaElement.HAVE_CURRENT_DATA;
    canvas.style.visibility = ready ? "visible" : "hidden";
    if (!ready) return;
    try {
      if (now - measuredAt >= MEASURE_GAP_MS) {
        measuredAt = now;
        measure(samples);
      }
      renderer.draw(video, gain);
    } catch {
      fallBack();
    }
  };

  canvas.addEventListener("webglcontextlost", fallBack);
  if (renderer && samples) frame = window.requestAnimationFrame(tick);
  else fallBack();

  return () => {
    window.cancelAnimationFrame(frame);
    canvas.removeEventListener("webglcontextlost", fallBack);
    renderer?.dispose();
    video.style.filter = "";
  };
};
