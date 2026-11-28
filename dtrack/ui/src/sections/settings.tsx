import { Box, Button, Card, CardContent, Typography } from '@mui/material';
import { ChangeEvent, useState } from 'react';
import {
  DataProvider,
  Title,
  useDataProvider,
  useNotify,
  usePermissions,
} from 'react-admin';

import {
  FAVICON_ACCEPT,
  FaviconMethods,
  fileToBase64,
  MAX_FAVICON_BYTES,
  reloadFavicon,
} from '../favicon';

const errorMessage = (error: unknown): string => {
  const e = error as { body?: { message?: string }; message?: string };
  return e?.body?.message || e?.message || 'Request failed';
};

/** Site-wide settings, for power users only (reached from the menu). */
export const SettingsPage = () => {
  const { permissions, isLoading } = usePermissions();
  const dataProvider = useDataProvider<DataProvider & FaviconMethods>();
  const notify = useNotify();
  const [file, setFile] = useState<File | null>(null);
  const [version, setVersion] = useState(() => Date.now());
  const [busy, setBusy] = useState(false);

  if (isLoading) return null;
  if (!permissions?.roles?.includes('power')) {
    return (
      <Card sx={{ mt: 2 }}>
        <Title title="Settings" />
        <CardContent>Only power users can change site settings.</CardContent>
      </Card>
    );
  }

  const onFileChange = (event: ChangeEvent<HTMLInputElement>) => {
    const chosen = event.target.files?.[0] ?? null;
    event.target.value = '';
    if (chosen && chosen.size > MAX_FAVICON_BYTES) {
      notify(`The favicon must be ${MAX_FAVICON_BYTES / 1024} KiB or smaller`, {
        type: 'error',
      });
      setFile(null);
      return;
    }
    setFile(chosen);
  };

  const run = async (action: () => Promise<unknown>, success: string) => {
    setBusy(true);
    try {
      await action();
      const now = Date.now();
      setVersion(now);
      reloadFavicon(now);
      setFile(null);
      notify(success, { type: 'success' });
    } catch (error) {
      notify(errorMessage(error), { type: 'error' });
    } finally {
      setBusy(false);
    }
  };

  const upload = () =>
    file &&
    run(async () => dataProvider.setFavicon(await fileToBase64(file)), 'Favicon updated');
  const restore = () =>
    run(() => dataProvider.clearFavicon(), 'Favicon restored to the default');

  return (
    <Card sx={{ mt: 2 }}>
      <Title title="Settings" />
      <CardContent>
        <Typography variant="h6" gutterBottom>
          Favicon
        </Typography>
        <Typography variant="body2" color="text.secondary" gutterBottom>
          The icon browsers show in tabs and bookmarks, for everyone. Upload a PNG or ICO
          file of up to {MAX_FAVICON_BYTES / 1024} KiB (a square image of 32×32 or 64×64
          pixels works best). Browsers cache favicons, so others may see the change only
          after a reload.
        </Typography>
        <Box sx={{ display: 'flex', alignItems: 'center', gap: 2, my: 2 }}>
          <img
            src={`/favicon.png?v=${version}`}
            alt="Current favicon"
            width={32}
            height={32}
          />
          <Button component="label" variant="outlined" disabled={busy}>
            Choose file
            <input
              hidden
              type="file"
              accept={FAVICON_ACCEPT}
              aria-label="Favicon file"
              onChange={onFileChange}
            />
          </Button>
          <Typography variant="body2">{file?.name ?? 'No file chosen'}</Typography>
        </Box>
        <Box sx={{ display: 'flex', gap: 2 }}>
          <Button variant="contained" disabled={!file || busy} onClick={upload}>
            Upload
          </Button>
          <Button disabled={busy} onClick={restore}>
            Restore default
          </Button>
        </Box>
      </CardContent>
    </Card>
  );
};
