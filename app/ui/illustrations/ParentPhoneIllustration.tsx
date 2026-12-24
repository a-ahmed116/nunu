import { useId } from "react";

interface IllustrationProps {
  className?: string;
}

export const ParentPhoneIllustration = ({ className }: IllustrationProps) => {
  const p = useId().replace(/\W/g, "");
  return (
    <svg className={className} viewBox="0 0 326 210" preserveAspectRatio="xMidYMid slice" aria-hidden="true" focusable="false">
    <defs>
    <linearGradient id={`${p}-bg`} x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="var(--il-sky-top)"/><stop offset="1" stopColor="var(--il-sky-bottom)"/></linearGradient>
    <radialGradient id={`${p}-glow`} cx=".5" cy=".5" r=".5"><stop offset="0" stopColor="var(--il-peach)" stopOpacity=".48"/><stop offset=".55" stopColor="var(--il-peach)" stopOpacity=".15"/><stop offset="1" stopColor="var(--il-peach)" stopOpacity="0"/></radialGradient>
    <radialGradient id={`${p}-scr`} cx=".5" cy=".5" r=".5"><stop offset="0" stopColor="var(--il-lilac)" stopOpacity=".34"/><stop offset="1" stopColor="var(--il-lilac)" stopOpacity="0"/></radialGradient>
    <linearGradient id={`${p}-wall`} x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="var(--il-dusk)"/><stop offset="1" stopColor="var(--il-dusk)"/></linearGradient>
    </defs>
    <rect width="326" height="210" fill={`url(#${p}-bg)`}/>
    <path d="M120 130V60a60 60 0 0 1 120 0v70z" fill="var(--il-lilac)" opacity=".07"/>
    <rect x="-10" y="92" width="190" height="130" rx="30" fill="var(--il-dusk)"/>
    <rect x="10" y="134" width="150" height="62" rx="18" fill="var(--il-violet)"/>
    <path d="M85 140V190" stroke="var(--il-dusk)" strokeWidth="3" strokeLinecap="round"/>
    <rect x="-16" y="112" width="46" height="110" rx="20" fill="var(--il-violet-hi)"/>
    <g transform="rotate(12 126 122)"><rect x="104" y="100" width="44" height="44" rx="14" fill="var(--il-lilac)" opacity=".85"/><path d="M112 122H140" stroke="var(--il-soft)" strokeWidth="2" strokeLinecap="round" opacity=".5"/></g>
    <path d="M24 210V64Q24 36 54 36" stroke="var(--il-lilac)" strokeWidth="3" fill="none" strokeLinecap="round"/>
    <path d="M42 34H70L64 48H48z" fill="var(--il-peach)"/>
    <circle cx="56" cy="50" r="130" fill={`url(#${p}-glow)`}/>
    <circle cx="238" cy="92" r="104" fill={`url(#${p}-scr)`}/>
    <path d="M180 168L256 172L290 235L204 240z" fill="var(--il-peach-lo)"/>
    <g transform="translate(196 18) rotate(-7 39 69)">
    <path d="M-10 96C-12 130-4 160 24 172L74 176C86 150 90 120 86 96z" fill="var(--il-peach-lo)"/>
    <rect width="78" height="138" rx="13" fill="var(--il-deep)" stroke="var(--il-soft)" strokeWidth="2" strokeOpacity=".75"/>
    <rect x="5" y="5" width="68" height="128" rx="9" fill="var(--il-dusk)"/>
    <rect x="5" y="5" width="68" height="40" rx="9" fill={`url(#${p}-wall)`}/>
    <rect x="5" y="62" width="68" height="71" rx="0" fill="var(--il-dusk)"/>
    <rect x="5" y="104" width="68" height="29" rx="9" fill="var(--il-dusk)"/>
    <path d="M14 44V66M24 44V66M34 44V66M44 44V66M54 44V66M64 44V66" stroke="var(--il-deep)" strokeWidth="2" strokeLinecap="round" opacity=".85"/>
    <path d="M12 66H66" stroke="var(--il-dusk)" strokeWidth="3" strokeLinecap="round"/>
    <ellipse cx="29" cy="78" rx="9" ry="8" fill="var(--il-skin-shade)"/>
    <path d="M18 84C24 74 58 72 66 88L66 118L18 118z" fill="var(--il-violet-hi)"/>
    <path d="M22 96C34 90 52 90 62 96" stroke="var(--il-violet-hi)" strokeWidth="2.5" fill="none" strokeLinecap="round"/>
    <rect x="12" y="12" width="28" height="11" rx="5.5" fill="var(--il-live)"/>
    <circle cx="19" cy="17.5" r="2.5" fill="var(--il-live-ink)"/>
    <rect x="25" y="15.5" width="11" height="4" rx="2" fill="var(--il-live-ink)"/>
    <circle cx="63" cy="17.5" r="5" fill="var(--il-deep)" opacity=".6"/>
    <rect x="-9" y="56" width="20" height="13" rx="6.5" fill="var(--il-peach)"/>
    <rect x="-9" y="73" width="20" height="13" rx="6.5" fill="var(--il-peach)"/>
    <rect x="-9" y="90" width="20" height="13" rx="6.5" fill="var(--il-peach)"/>
    <g transform="rotate(-25 70 107)"><rect x="58" y="100" width="28" height="15" rx="7.5" fill="var(--il-peach)"/></g>
    </g>
    </svg>
  );
};
