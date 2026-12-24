import { StatusDot, type StatusState } from "./StatusDot";
import styles from "./CheckRow.module.css";

interface CheckRowProps {
  state: StatusState;
  label: string;
  detail: string;
}

export const CheckRow = ({ state, label, detail }: CheckRowProps) => (
  <li className={styles.row}>
    <StatusDot state={state} />
    <div className={styles.text}>
      <span className={styles.label}>{label}</span>
      <span className={styles.detail}>{detail}</span>
    </div>
  </li>
);
