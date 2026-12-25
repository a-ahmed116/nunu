import { useI18n } from "../core/useI18n";
import { BatteryIcon, FlashIcon } from "./icons";
import styles from "./BatteryChip.module.css";

const LOW_BATTERY_LEVEL = 0.2;

interface BatteryChipProps {
  level: number;
  charging: boolean;
}

export const BatteryChip = ({ level, charging }: BatteryChipProps) => {
  const { tf } = useI18n();
  const percent = Math.round(level * 100);
  const low = !charging && percent <= LOW_BATTERY_LEVEL * 100;

  return (
    <div
      role="img"
      className={low ? styles.low : styles.battery}
      aria-label={tf(charging ? "battery.ariaCharging" : "battery.aria", { n: percent })}
    >
      <BatteryIcon level={level} />
      {charging ? <FlashIcon className={styles.bolt} /> : null}
      <span>{tf("battery.percent", { n: percent })}</span>
    </div>
  );
};
