import { useConnectStore } from "../core/connectStore";
import { useI18n } from "../core/useI18n";
import { Notice } from "./Notice";

export const ConnectionNotice = () => {
  const { t } = useI18n();
  const error = useConnectStore((state) => state.error);
  const connection = useConnectStore((state) => state.connection);
  if (error) return <Notice>{t(`errors.${error}`)}</Notice>;
  if (connection === "closed") return <Notice fault>{t("errors.offline")}</Notice>;
  return null;
};
