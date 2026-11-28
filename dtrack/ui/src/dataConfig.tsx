import { SilentRequest } from '@azure/msal-browser';
import postgrestRestProvider, {
  defaultPrimaryKeys,
  defaultSchema,
} from '@raphiniert/ra-data-postgrest';
import { MsalHttpClientParams, msalRefreshAuth } from 'ra-auth-msal';
import { addRefreshAuthToDataProvider, fetchUtils, Options } from 'react-admin';

import { msalInstance, tokenRequest } from './authConfig';
import { config } from './config';
import { withFaviconMethods } from './favicon';

type MsalHttpClientParamsRequiredTokenRequest = MsalHttpClientParams & {
  tokenRequest: SilentRequest;
};

const postgrestHttpClient =
  ({ msalInstance, tokenRequest }: MsalHttpClientParamsRequiredTokenRequest) =>
  async (url: string, options: Options = {}) => {
    const account = msalInstance.getActiveAccount() || undefined;
    const authResult = await msalInstance.acquireTokenSilent({
      account,
      ...tokenRequest,
    });
    const token = authResult && authResult.idToken;
    const user = { authenticated: !!token, token: `Bearer ${token}` };
    return fetchUtils.fetchJson(url, { ...options, user });
  };

const httpClient = postgrestHttpClient({ msalInstance, tokenRequest });

export const dataProvider = addRefreshAuthToDataProvider(
  withFaviconMethods(
    postgrestRestProvider({
      apiUrl: config.apiBaseUri,
      httpClient,
      defaultListOp: 'eq',
      primaryKeys: defaultPrimaryKeys,
      schema: defaultSchema,
    }),
    httpClient,
    config.apiBaseUri,
  ),
  msalRefreshAuth({
    msalInstance,
    tokenRequest,
  }),
);
