import styles from "./CodeDisplay.module.css";

interface CodeDisplayProps {
  code: string;
}

export const CodeDisplay = ({ code }: CodeDisplayProps) => (
  <div className={styles.block}>
    <p className={styles.code} data-numeric dir="ltr">
      {code}
    </p>
  </div>
);
