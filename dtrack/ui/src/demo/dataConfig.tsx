import postgrestRestProvider, {
  defaultPrimaryKeys,
  defaultSchema,
} from '@raphiniert/ra-data-postgrest';
import { fetchUtils, Options } from 'react-admin';

import { config } from '../config';
const postgrestHttpClient =
  () =>
  async (url: string, options: Options = {}) => {
    const token = localStorage.getItem('demo-token');
    const user = { authenticated: !!token, token: `Bearer ${token}` };
    return fetchUtils.fetchJson(url, { ...options, user });
  };
export const demoDataProvider = postgrestRestProvider({
  apiUrl: config.apiBaseUri,
  httpClient: postgrestHttpClient(),
  defaultListOp: 'eq',
  primaryKeys: defaultPrimaryKeys,
  schema: defaultSchema,
});
