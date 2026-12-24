import styles from "./icons.module.css";

interface IconProps {
  className?: string;
}

const common = {
  viewBox: "0 0 24 24",
  fill: "none",
  stroke: "currentColor",
  strokeWidth: 2,
  strokeLinecap: "round" as const,
  strokeLinejoin: "round" as const,
  "aria-hidden": true,
  focusable: false,
};

const join = (...names: Array<string | undefined>): string => names.filter(Boolean).join(" ");

export const CloseIcon = ({ className }: IconProps) => (
  <svg {...common} className={join(styles.icon, className)}>
    <path d="M6 6l12 12M18 6L6 18" />
  </svg>
);

export const SettingsIcon = ({ className }: IconProps) => (
  <svg {...common} className={join(styles.icon, className)}>
    <circle cx="12" cy="12" r="3.2" />
    <path d="M12 3.5v2.2M12 18.3v2.2M3.5 12h2.2M18.3 12h2.2M6 6l1.6 1.6M16.4 16.4L18 18M18 6l-1.6 1.6M7.6 16.4L6 18" />
  </svg>
);

export const BackIcon = ({ className }: IconProps) => (
  <svg {...common} className={join(styles.icon, styles.back, className)}>
    <path d="M9 5l7 7-7 7" />
  </svg>
);

export const ChevronIcon = ({ className }: IconProps) => (
  <svg {...common} className={join(styles.icon, styles.forward, className)}>
    <path d="M9 5l7 7-7 7" />
  </svg>
);

export const CotIcon = ({ className }: IconProps) => (
  <svg {...common} className={join(styles.icon, className)}>
    <rect x="3.5" y="6.5" width="17" height="11" rx="2.5" />
    <path d="M6.5 6.5v11M10 6.5v11M14 6.5v11M17.5 6.5v11M5 20v-2.5M19 20v-2.5" />
  </svg>
);

export const CameraIcon = ({ className }: IconProps) => (
  <svg {...common} className={join(styles.icon, className)}>
    <rect x="3" y="7" width="12" height="10" rx="3" />
    <path d="M15 11l6-3v8l-6-3" />
  </svg>
);

export const QrIcon = ({ className }: IconProps) => (
  <svg {...common} className={join(styles.icon, className)}>
    <rect x="4" y="4" width="6" height="6" rx="1.5" />
    <rect x="14" y="4" width="6" height="6" rx="1.5" />
    <rect x="4" y="14" width="6" height="6" rx="1.5" />
    <path d="M14 14h2.5v2.5M20 14v.01M14 20h2.5M20 17.5V20" />
  </svg>
);
