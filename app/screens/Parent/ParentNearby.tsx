import type { PeerListItem } from "../../../shared/protocol";
import { useI18n } from "../../core/useI18n";
import { Button, StatusTile, Tile } from "../../ui";
import styles from "./Parent.module.css";

interface ParentNearbyProps {
  babies: PeerListItem[];
  onConnect: (babyId: string) => void;
  onUseQr: () => void;
}

export const ParentNearby = ({ babies, onConnect, onUseQr }: ParentNearbyProps) => {
  const { t } = useI18n();

  return (
    <>
      <h1 className={styles.title}>{t("parent.nearbyTitle")}</h1>
      {babies.length === 0 ? (
        <Tile tone="secondary" className={styles.dominant}>
          <p className={styles.heading}>{t("parent.emptyTitle")}</p>
          <div className={styles.statusRow}>
            <StatusTile state="searching" />
            <span>{t("parent.searching")}</span>
          </div>
        </Tile>
      ) : (
        <ul className={styles.list}>
          {babies.map((baby) => (
            <li key={baby.id}>
              <Tile tone="secondary" className={styles.row}>
                <div className={styles.rowText}>
                  <span className={styles.rowName}>{baby.name}</span>
                  {baby.busy ? <span className={styles.rowNote}>{t("common.busy")}</span> : null}
                </div>
                <Button variant="primary" disabled={baby.busy} onClick={() => onConnect(baby.id)}>
                  {t("common.connect")}
                </Button>
              </Tile>
            </li>
          ))}
        </ul>
      )}
      <Button onClick={onUseQr}>{t("parent.useQr")}</Button>
    </>
  );
};
