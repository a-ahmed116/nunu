import { useSyncExternalStore } from "react";
import { getOfflineState, subscribeOffline, type OfflineState } from "./offline";

export const useOfflineState = (): OfflineState => useSyncExternalStore(subscribeOffline, getOfflineState);
