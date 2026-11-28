import { CssBaseline } from '@mui/material';
import { ReactQueryDevtools } from '@tanstack/react-query-devtools';
import { LayoutProps } from 'react-admin';
import { Layout } from 'react-admin';

export const CustomLayout = (props: LayoutProps) => (
  <>
    <CssBaseline />
    <Layout {...props} />
    <ReactQueryDevtools initialIsOpen={false} buttonPosition="bottom-left" />
  </>
);
