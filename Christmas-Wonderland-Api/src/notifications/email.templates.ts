/** Escapes text for safe inclusion in HTML email bodies. */
export function escapeHtml(text: string): string {
  return text
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export interface FestiveEmail {
  subject: string;
  html: string;
  text: string;
}

/**
 * A festive, email-client-safe layout (tables + inline styles).
 * `paragraphs` are plain text and are escaped here.
 */
export function festiveEmail(opts: {
  subject: string;
  emoji: string;
  heading: string;
  greetingName?: string;
  paragraphs: string[];
  ctaLabel?: string;
  ctaUrl?: string;
}): FestiveEmail {
  const greeting = opts.greetingName ? `Hi ${opts.greetingName},` : 'Hi there,';
  const paras = opts.paragraphs
    .map(
      (p) =>
        `<p style="margin:0 0 14px;font-size:15px;line-height:1.6;color:#e8ecf4;">${escapeHtml(p).replace(/\n/g, '<br>')}</p>`,
    )
    .join('');
  const cta =
    opts.ctaLabel && opts.ctaUrl
      ? `<p style="margin:22px 0 6px;text-align:center;"><a href="${escapeHtml(opts.ctaUrl)}" style="display:inline-block;background:#e53935;color:#ffffff;text-decoration:none;font-weight:bold;padding:12px 26px;border-radius:24px;font-size:15px;">${escapeHtml(opts.ctaLabel)}</a></p>`
      : '';

  const html = `<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escapeHtml(opts.subject)}</title></head>
<body style="margin:0;padding:0;background:#050b18;font-family:Arial,Helvetica,sans-serif;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#050b18;padding:24px 12px;">
<tr><td align="center">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#0d1a33;border:1px solid #2a3a5c;border-radius:18px;overflow:hidden;">
<tr><td style="background:linear-gradient(135deg,#7f1d1d,#14532d);background-color:#14532d;padding:26px 24px;text-align:center;">
<div style="font-size:44px;line-height:1;">${opts.emoji}</div>
<div style="margin-top:8px;font-size:13px;letter-spacing:3px;color:#ffd54f;font-weight:bold;">CHRISTMAS WONDERLAND</div>
<h1 style="margin:8px 0 0;font-size:24px;color:#fff8e1;">${escapeHtml(opts.heading)}</h1>
</td></tr>
<tr><td style="padding:26px 26px 18px;">
<p style="margin:0 0 14px;font-size:15px;color:#fff8e1;font-weight:bold;">${escapeHtml(greeting)}</p>
${paras}
${cta}
</td></tr>
<tr><td style="padding:14px 24px 22px;text-align:center;font-size:12px;color:#8a97b3;border-top:1px solid #1f2d4a;">
🎄 Sent by the Christmas Wonderland elves &middot; Keep the secret until the Grand Reveal!
</td></tr>
</table>
</td></tr></table>
</body></html>`;

  const text = [
    greeting,
    '',
    ...opts.paragraphs.flatMap((p) => [p, '']),
    opts.ctaLabel && opts.ctaUrl ? `${opts.ctaLabel}: ${opts.ctaUrl}` : '',
    '',
    '— The Christmas Wonderland elves',
  ]
    .join('\n')
    .trim();

  return { subject: opts.subject, html, text };
}
