using System.Net;
using Microsoft.AspNetCore.Http;

namespace FSH.Modules.Identity.Services;

/// <summary>
/// NopQueue: the account confirmation email and the page its link opens, in Italian or English. The
/// language comes from the request (Accept-Language, sent by the players app with the app language);
/// Italian unless English is asked for.
/// </summary>
internal static class NopQueueAccountEmails
{
    public const string LanguageQueryKey = "lang";

    /// <summary>"en" when the request asks for English first, otherwise "it".</summary>
    public static string LanguageOf(HttpContext? context)
    {
        string? header = context?.Request.Headers.AcceptLanguage.ToString();
        return Normalize(header?.Split(',')[0].Split(';')[0]);
    }

    /// <summary>"en" for English, otherwise "it".</summary>
    public static string Normalize(string? language) =>
        language is not null && language.Trim().StartsWith("en", StringComparison.OrdinalIgnoreCase) ? "en" : "it";

    public static (string Subject, string Html) Confirmation(string language, string name, string confirmationUrl)
    {
        bool en = language == "en";
        string url = WebUtility.HtmlEncode(confirmationUrl);
        string subject = en ? "Confirm your email address" : "Conferma il tuo indirizzo email";
        string body = $"""
            <p style="margin:0 0 16px;font-size:16px;line-height:1.6;color:#1C2230;">{(en ? "Hi" : "Ciao")} {WebUtility.HtmlEncode(name)},</p>
            <p style="margin:0 0 8px;font-size:16px;line-height:1.6;color:#1C2230;">{(en
                ? "welcome to NopQueue! To activate your account, confirm your email address:"
                : "benvenuto in NopQueue! Per attivare il tuo account conferma il tuo indirizzo email:")}</p>
            <p style="margin:28px 0;text-align:center;">
              <a href="{url}" style="display:inline-block;padding:14px 32px;background:#126EA5;color:#ffffff;text-decoration:none;font-size:16px;font-weight:600;border-radius:10px;">{(en ? "Confirm email" : "Conferma l'email")}</a>
            </p>
            <p style="margin:0 0 6px;font-size:13px;line-height:1.6;color:#5B6475;">{(en
                ? "If the button doesn't work, copy this link into your browser:"
                : "Se il pulsante non funziona, copia questo link nel browser:")}</p>
            <p style="margin:0 0 24px;font-size:13px;line-height:1.6;word-break:break-all;"><a href="{url}" style="color:#126EA5;">{url}</a></p>
            <p style="margin:0;font-size:13px;line-height:1.6;color:#5B6475;">{(en
                ? "Then go back to the app and sign in. If you didn't create a NopQueue account, ignore this email."
                : "Poi torna nell'app ed effettua l'accesso. Se non hai creato tu un account NopQueue, ignora questa email.")}</p>
            """;
        return (subject, Layout(subject, body, en ? "Automated message, please do not reply." : "Messaggio automatico, non rispondere."));
    }

    public static (string Subject, string Html) AccountDeletion(string language, string deletionUrl)
    {
        bool en = language == "en";
        string url = WebUtility.HtmlEncode(deletionUrl);
        string subject = en ? "Delete your NopQueue account" : "Elimina il tuo account NopQueue";
        string body = $"""
            <p style="margin:0 0 8px;font-size:16px;line-height:1.6;color:#1C2230;">{(en
                ? "We received a request to delete your NopQueue account. To go on, open this link within 24 hours:"
                : "Abbiamo ricevuto la richiesta di eliminare il tuo account NopQueue. Per procedere apri questo link entro 24 ore:")}</p>
            <p style="margin:28px 0;text-align:center;">
              <a href="{url}" style="display:inline-block;padding:14px 32px;background:#B3261E;color:#ffffff;text-decoration:none;font-size:16px;font-weight:600;border-radius:10px;">{(en ? "Go to deletion" : "Vai all'eliminazione")}</a>
            </p>
            <p style="margin:0 0 6px;font-size:13px;line-height:1.6;color:#5B6475;">{(en
                ? "If the button doesn't work, copy this link into your browser:"
                : "Se il pulsante non funziona, copia questo link nel browser:")}</p>
            <p style="margin:0 0 24px;font-size:13px;line-height:1.6;word-break:break-all;"><a href="{url}" style="color:#126EA5;">{url}</a></p>
            <p style="margin:0;font-size:13px;line-height:1.6;color:#5B6475;">{(en
                ? "If you didn't ask for this, ignore this email: your account stays as it is."
                : "Se non l'hai chiesto tu, ignora questa email: il tuo account resta com'è.")}</p>
            """;
        return (subject, Layout(subject, body, en ? "Automated message, please do not reply." : "Messaggio automatico, non rispondere."));
    }

    /// <summary>The page the confirmation link opens in the browser.</summary>
    public static string ConfirmedPage(string language, bool confirmed)
    {
        bool en = language == "en";
        string title, text;
        if (confirmed)
        {
            title = en ? "Email confirmed" : "Email confermata";
            text = en
                ? "Your NopQueue account is active. Go back to the app and sign in with your email and password."
                : "Il tuo account NopQueue è attivo. Torna nell'app ed effettua l'accesso con email e password.";
        }
        else
        {
            title = en ? "Link not valid" : "Link non valido";
            text = en
                ? "This link has expired or the email was already confirmed. Try signing in from the app; if it doesn't work, register again or contact your club."
                : "Il link è scaduto oppure l'email è già stata confermata. Prova ad accedere dall'app; se non funziona registrati di nuovo o contatta il tuo club.";
        }
        string body = $"""
            <p style="margin:0 0 12px;text-align:center;font-size:44px;">{(confirmed ? "✅" : "⚠️")}</p>
            <p style="margin:0;text-align:center;font-size:16px;line-height:1.6;color:#1C2230;">{text}</p>
            """;
        return Layout(title, body, "NopQueue · Club like a social");
    }

    private static string Layout(string title, string body, string footer) => $"""
        <!DOCTYPE html>
        <html>
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1.0">
          <title>{WebUtility.HtmlEncode(title)}</title>
        </head>
        <body style="margin:0;padding:0;background:#F6F8FB;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Arial,sans-serif;">
          <table role="presentation" style="width:100%;border-collapse:collapse;">
            <tr>
              <td align="center" style="padding:32px 12px;">
                <table role="presentation" style="width:100%;max-width:560px;border-collapse:collapse;background:#ffffff;border-radius:16px;overflow:hidden;">
                  <tr>
                    <td style="padding:28px 32px;text-align:center;background:#0B2A6E;background-image:linear-gradient(120deg,#0B2A6E,#126EA5 45%,#24C399 75%,#8EE642);">
                      <div style="color:#ffffff;font-size:28px;font-weight:800;letter-spacing:6px;">NOPQUEUE</div>
                      <div style="color:#ffffff;font-size:11px;font-weight:600;letter-spacing:3px;margin-top:4px;">CLUB LIKE A SOCIAL</div>
                    </td>
                  </tr>
                  <tr>
                    <td style="padding:32px;">
                      <h1 style="margin:0 0 20px;font-size:22px;color:#0B2A6E;">{WebUtility.HtmlEncode(title)}</h1>
                      {body}
                    </td>
                  </tr>
                  <tr>
                    <td style="padding:16px 32px;background:#F2F6FA;text-align:center;font-size:12px;color:#8A93A3;">{WebUtility.HtmlEncode(footer)}</td>
                  </tr>
                </table>
              </td>
            </tr>
          </table>
        </body>
        </html>
        """;
}
