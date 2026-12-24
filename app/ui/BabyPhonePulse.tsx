import { CotIcon } from "./icons";
import { PulseRing } from "./PulseRing";
import styles from "./BabyPhonePulse.module.css";

export const BabyPhonePulse = () => (
  <PulseRing>
    <CotIcon className={styles.icon} />
  </PulseRing>
);
