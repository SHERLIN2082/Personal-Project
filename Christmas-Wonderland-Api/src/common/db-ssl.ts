/**
 * TLS settings for the MySQL connection. Hosted MySQL services such as
 * TiDB Cloud require encrypted connections: set DATABASE_SSL=true.
 * The server certificate is always verified against the system CAs.
 */
export function dbSsl(
  value: string | undefined = process.env.DATABASE_SSL,
): { minVersion: 'TLSv1.2'; rejectUnauthorized: true } | undefined {
  return value === 'true' ? { minVersion: 'TLSv1.2', rejectUnauthorized: true } : undefined;
}
