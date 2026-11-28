import SettingsIcon from '@mui/icons-material/Settings';
import { CssBaseline } from '@mui/material';
import { ReactQueryDevtools } from '@tanstack/react-query-devtools';
import {
  Layout,
  LayoutProps,
  Menu,
  usePermissions,
  useResourceDefinitions,
} from 'react-admin';

// The default menu (dashboard + every listable resource), plus Settings for
// power users.
const CustomMenu = () => {
  const resources = useResourceDefinitions();
  const { permissions } = usePermissions();
  return (
    <Menu>
      <Menu.DashboardItem />
      {Object.keys(resources)
        .filter((name) => resources[name].hasList)
        .map((name) => (
          <Menu.ResourceItem key={name} name={name} />
        ))}
      {permissions?.roles?.includes('power') && (
        <Menu.Item to="/settings" primaryText="Settings" leftIcon={<SettingsIcon />} />
      )}
    </Menu>
  );
};

export const CustomLayout = (props: LayoutProps) => (
  <>
    <CssBaseline />
    <Layout {...props} menu={CustomMenu} />
    <ReactQueryDevtools initialIsOpen={false} buttonPosition="bottom-left" />
  </>
);
