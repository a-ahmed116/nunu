import { BrowserRouter, Navigate, Route, Routes } from "react-router";
import { ROUTES } from "./core/routes";
import { Baby } from "./screens/Baby/Baby";
import { Parent } from "./screens/Parent/Parent";
import { Role } from "./screens/Role/Role";

export const App = () => (
  <BrowserRouter>
    <Routes>
      <Route path={ROUTES.HOME} element={<Role />} />
      <Route path={ROUTES.BABY} element={<Baby />} />
      <Route path={ROUTES.PARENT} element={<Parent />} />
      <Route path="*" element={<Navigate to={ROUTES.HOME} replace />} />
    </Routes>
  </BrowserRouter>
);
