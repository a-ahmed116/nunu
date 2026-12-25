import { withVideoBitrate } from "./peer";

const PARAMS = "x-google-start-bitrate=1500;x-google-min-bitrate=500;x-google-max-bitrate=4000";

const sdp = [
  "v=0",
  "m=audio 9 UDP/TLS/RTP/SAVPF 111",
  "a=rtpmap:111 opus/48000/2",
  "a=fmtp:111 minptime=10;useinbandfec=1",
  "m=video 9 UDP/TLS/RTP/SAVPF 96 97 98",
  "a=rtpmap:96 VP8/90000",
  "a=rtpmap:97 rtx/90000",
  "a=fmtp:97 apt=96",
  "a=rtpmap:98 H264/90000",
  "a=fmtp:98 profile-level-id=42e01f",
  "",
].join("\r\n");

describe("withVideoBitrate", () => {
  it("adds the bitrate to video codecs only, creating a missing fmtp line", () => {
    expect(withVideoBitrate(sdp)).toBe(
      sdp
        .replace("a=rtpmap:96 VP8/90000", `a=rtpmap:96 VP8/90000\r\na=fmtp:96 ${PARAMS}`)
        .replace("profile-level-id=42e01f", `profile-level-id=42e01f;${PARAMS}`),
    );
  });

  it("changes nothing on a second pass", () => {
    const once = withVideoBitrate(sdp);
    expect(withVideoBitrate(once)).toBe(once);
  });
});
