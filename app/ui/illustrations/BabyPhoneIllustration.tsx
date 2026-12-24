import { useId } from "react";

interface IllustrationProps {
  className?: string;
}

export const BabyPhoneIllustration = ({ className }: IllustrationProps) => {
  const p = useId().replace(/\W/g, "");
  return (
    <svg className={className} viewBox="0 0 326 210" preserveAspectRatio="xMidYMid slice" aria-hidden="true" focusable="false">
    <defs>
    <linearGradient id={`${p}-bg`} x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="var(--il-sky-top)"/><stop offset="1" stopColor="var(--il-sky-bottom)"/></linearGradient>
    <radialGradient id={`${p}-glow`} cx=".5" cy=".5" r=".5"><stop offset="0" stopColor="var(--il-peach)" stopOpacity=".5"/><stop offset=".55" stopColor="var(--il-peach)" stopOpacity=".16"/><stop offset="1" stopColor="var(--il-peach)" stopOpacity="0"/></radialGradient>
    <linearGradient id={`${p}-gloss`} x1="0" y1="0" x2="1" y2="1"><stop offset="0" stopColor="var(--il-lilac)" stopOpacity=".28"/><stop offset=".5" stopColor="var(--il-lilac)" stopOpacity="0"/></linearGradient>
    </defs>
    <rect width="326" height="210" fill={`url(#${p}-bg)`}/>
    <path d="M20 150V76a78 78 0 0 1 156 0v74z" fill="var(--il-lilac)" opacity=".09"/>
    <rect y="165" width="326" height="45" fill="var(--il-floor)"/>
    <path d="M0 165H326" stroke="var(--il-floor-line)" strokeWidth="2"/>
    <rect x="14" y="142" width="172" height="23" rx="6" fill="var(--il-violet)"/>
    <ellipse cx="62" cy="136" rx="27" ry="9" fill="var(--il-soft)" opacity=".28"/>
    <ellipse cx="64" cy="128" rx="16" ry="13" fill="var(--il-skin)" opacity=".88"/>
    <path d="M80 142C84 112 128 106 158 118C176 110 190 120 190 142z" fill="var(--il-lilac-lo)"/>
    <path d="M100 126C124 136 158 136 184 126" stroke="var(--il-lilac-hi)" strokeWidth="3" fill="none" strokeLinecap="round" opacity=".6"/>
    <path d="M92 142C94 130 100 124 108 121" stroke="var(--il-violet-hi)" strokeWidth="3" fill="none" strokeLinecap="round" opacity=".7"/>
    <g stroke="var(--il-lilac-hi)" strokeWidth="4" strokeLinecap="round" opacity=".6">
    <path d="M24 66V160M42 66V160M60 66V160M78 66V160M96 66V160M114 66V160M132 66V160M150 66V160M168 66V160"/>
    </g>
    <path d="M12 66H188" stroke="var(--il-lilac)" strokeWidth="8" strokeLinecap="round"/>
    <path d="M12 150H188" stroke="var(--il-lilac)" strokeWidth="6" strokeLinecap="round" opacity=".8"/>
    <path d="M12 54V168M188 54V168" stroke="var(--il-lilac)" strokeWidth="9" strokeLinecap="round"/>
    <circle cx="12" cy="52" r="6" fill="var(--il-lilac-hi)"/><circle cx="188" cy="52" r="6" fill="var(--il-lilac-hi)"/>
    <rect x="229" y="148" width="8" height="12" fill="var(--il-violet)"/>
    <path d="M212 165H254L248 158H218z" fill="var(--il-violet)"/>
    <rect x="214" y="78" width="38" height="70" rx="8" fill="var(--il-deep)" stroke="var(--il-lilac)" strokeWidth="2"/>
    <rect x="218" y="84" width="30" height="58" rx="5" fill="var(--il-deep)"/>
    <rect x="218" y="84" width="30" height="58" rx="5" fill={`url(#${p}-gloss)`}/>
    <circle cx="233" cy="80.6" r="1.6" fill="var(--il-peach)"/>
    <path d="M252 88V138" stroke="var(--il-peach)" strokeWidth="2" strokeLinecap="round" opacity=".6"/>
    <ellipse cx="268" cy="171" rx="90" ry="9" fill="var(--il-peach)" opacity=".14"/>
    <circle cx="292" cy="112" r="120" fill={`url(#${p}-glow)`}/>
    <ellipse cx="292" cy="164" rx="14" ry="4" fill="var(--il-violet)"/>
    <rect x="290.5" y="114" width="3" height="50" fill="var(--il-lilac)"/>
    <path d="M274 114L310 114L302 88H282z" fill="var(--il-peach)"/>
    <ellipse cx="292" cy="114" rx="18" ry="3" fill="var(--il-peach-hi)"/>
    </svg>
  );
};
