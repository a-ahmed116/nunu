interface IconProps {
  className?: string;
}

const common = {
  width: 48,
  height: 48,
  viewBox: "0 0 48 48",
  fill: "none",
  stroke: "currentColor",
  strokeWidth: 2,
  strokeLinecap: "round" as const,
  strokeLinejoin: "round" as const,
  "aria-hidden": true,
  focusable: false,
};

export const CotIcon = ({ className }: IconProps) => (
  <svg {...common} className={className}>
    <path d="M6 12v28M42 12v28M6 24h36M6 34h36" />
    <path d="M12 24v10M20 24v10M28 24v10M36 24v10" />
    <path d="M6 40h36" />
  </svg>
);

export const PhoneWavesIcon = ({ className }: IconProps) => (
  <svg {...common} className={className}>
    <rect x="16" y="6" width="16" height="36" rx="3" />
    <path d="M22 37h4" />
    <path d="M10 18c-2 4-2 8 0 12M6 14c-4 7-4 13 0 20" />
    <path d="M38 18c2 4 2 8 0 12M42 14c4 7 4 13 0 20" />
  </svg>
);
