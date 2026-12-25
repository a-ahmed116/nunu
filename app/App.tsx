import { BrowserRouter, Navigate, Route, Routes } from "react-router";
import { ROUTES } from "./core/routes";
import { Baby } from "./screens/Baby/Baby";
import { Parent } from "./screens/Parent/Parent";
import { Privacy } from "./screens/Privacy/Privacy";
import { Role } from "./screens/Role/Role";
import { Settings } from "./screens/Settings/Settings";

export const App = () => (
  <BrowserRouter>
    <Routes>
      <Route path={ROUTES.HOME} element={<Role />} />
      <Route path={ROUTES.BABY} element={<Baby />} />
      <Route path={ROUTES.PARENT} element={<Parent />} />
      <Route path={ROUTES.SETTINGS} element={<Settings />} />
      <Route path={ROUTES.PRIVACY} element={<Privacy />} />
      <Route path="*" element={<Navigate to={ROUTES.HOME} replace />} />
    </Routes>
  </BrowserRouter>
);
