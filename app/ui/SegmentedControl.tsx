import { useId } from "react";
import styles from "./SegmentedControl.module.css";

interface SegmentedOption<Value extends string> {
  value: Value;
  label: string;
  lang?: string;
}

interface SegmentedControlProps<Value extends string> {
  legend: string;
  value: Value;
  options: SegmentedOption<Value>[];
  onChange: (value: Value) => void;
}

export const SegmentedControl = <Value extends string>({ legend, value, options, onChange }: SegmentedControlProps<Value>) => {
  const name = useId();
  return (
    <fieldset className={styles.group}>
      <legend className={styles.legend}>{legend}</legend>
      <div className={styles.track}>
        {options.map((option) => (
          <label key={option.value} className={styles.option} lang={option.lang}>
            <input
              type="radio"
              name={name}
              value={option.value}
              checked={option.value === value}
              className={styles.input}
              onChange={() => onChange(option.value)}
            />
            <span className={styles.label}>{option.label}</span>
          </label>
        ))}
      </div>
    </fieldset>
  );
};
