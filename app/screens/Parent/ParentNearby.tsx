import type { PeerListItem } from "../../../shared/protocol";
import { useI18n } from "../../core/useI18n";
import { BabyPhonePulse, Button, Card, CotIcon, QrIcon, Title } from "../../ui";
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
      <Title>{t("parent.nearbyTitle")}</Title>
      {babies.length === 0 ? (
        <div className={styles.center}>
          <BabyPhonePulse />
          <p className={styles.heading}>{t("parent.searching")}</p>
          <p className={styles.lead}>{t("parent.emptyTitle")}</p>
        </div>
      ) : (
        <ul className={styles.list}>
          {babies.map((baby) => (
            <li key={baby.id}>
              <Card className={styles.row}>
                <span className={styles.rowIcon}>
                  <CotIcon />
                </span>
                <div className={styles.rowText}>
                  <span className={styles.rowName}>{baby.name}</span>
                  <span className={baby.away || baby.busy ? styles.rowBusy : styles.rowReady}>
                    {t(baby.away ? "parent.outcome.away" : baby.busy ? "common.busy" : "status.ready")}
                  </span>
                </div>
                {baby.away ? null : (
                  <Button variant="primary" compact disabled={baby.busy} onClick={() => onConnect(baby.id)}>
                    {t("common.connect")}
                  </Button>
                )}
              </Card>
            </li>
          ))}
        </ul>
      )}
      <div className={styles.spacer} />
      <Button block onClick={onUseQr}>
        <QrIcon />
        {t("parent.useQr")}
      </Button>
    </>
  );
};
