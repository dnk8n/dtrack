import postgrestRestProvider, {
  defaultPrimaryKeys,
  defaultSchema,
} from '@raphiniert/ra-data-postgrest';
import { fetchUtils, Options } from 'react-admin';

import { config } from '../config';
import { withFaviconMethods } from '../favicon';

const postgrestHttpClient =
  () =>
  async (url: string, options: Options = {}) => {
    const token = localStorage.getItem('demo-token');
    const user = { authenticated: !!token, token: `Bearer ${token}` };
    return fetchUtils.fetchJson(url, { ...options, user });
  };
const httpClient = postgrestHttpClient();
export const demoDataProvider = withFaviconMethods(
  postgrestRestProvider({
    apiUrl: config.apiBaseUri,
    httpClient,
    defaultListOp: 'eq',
    primaryKeys: defaultPrimaryKeys,
    schema: defaultSchema,
  }),
  httpClient,
  config.apiBaseUri,
);
