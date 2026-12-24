import { StatusTile, type StatusTileState } from "./StatusTile";
import styles from "./CheckRow.module.css";

interface CheckRowProps {
  state: StatusTileState;
  label: string;
  detail: string;
}

export const CheckRow = ({ state, label, detail }: CheckRowProps) => (
  <li className={styles.row}>
    <StatusTile state={state} />
    <div className={styles.text}>
      <span className={styles.label}>{label}</span>
      <span className={styles.detail}>{detail}</span>
    </div>
  </li>
);
