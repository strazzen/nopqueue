using System.Globalization;
using FSH.Modules.Push.Contracts;

namespace FSH.Modules.Push.Services;

/// <summary>Title and text of each template in Italian and English; {arg} placeholders, dates in the language.</summary>
public static class PushTexts
{
    private static readonly Dictionary<string, (string Title, string Body)> It = new(StringComparer.Ordinal)
    {
        [PushTemplates.MessageDirect] = ("{name}", "{text}"),
        [PushTemplates.MessageMatch] = ("Partita {court} · {when}", "{name}: {text}"),
        [PushTemplates.MessageClub] = ("{club}", "{text}"),
        [PushTemplates.Announcement] = ("{club}: {title}", "{text}"),
        [PushTemplates.AnnouncementUpdated] = ("{club}: {title}", "Aggiornato · {text}"),
        [PushTemplates.MatchJoined] = ("Partita {court} · {when}", "{name} si è unito alla partita ({count}/4)"),
        [PushTemplates.MatchLeft] = ("Partita {court} · {when}", "{name} ha lasciato la partita ({count}/4)"),
        [PushTemplates.MatchFull] = ("Partita completa!", "{court} · {when} · {club}"),
        [PushTemplates.MatchCancelled] = ("Partita annullata", "{court} · {when} · {club}"),
        [PushTemplates.MatchAdded] = ("Sei in una partita", "{court} · {when} · {club}"),
        [PushTemplates.MatchReminder] = ("Si gioca tra poco", "{court} · {when} · {club}"),
        [PushTemplates.MatchResult] = ("Risultato da confermare", "Vincono {winners} {score} · {court} · {when}"),
        [PushTemplates.MatchResultDisputed] = ("Risultato contestato", "{name} non è d'accordo · {court} · {when}"),
        [PushTemplates.MatchResultConfirmed] = ("Risultato confermato", "Vincono {winners} {score} · {court} · {when}"),
        [PushTemplates.DocumentExpiring] = ("Documento in scadenza", "{document} scade il {expires}: caricane uno nuovo"),
        [PushTemplates.DocumentApproved] = ("Documento approvato", "{club} ha approvato: {document}"),
        [PushTemplates.DocumentRejected] = ("Documento rifiutato", "{club} non ha accettato {document}. {reason}"),
    };

    private static readonly Dictionary<string, (string Title, string Body)> En = new(StringComparer.Ordinal)
    {
        [PushTemplates.MessageDirect] = ("{name}", "{text}"),
        [PushTemplates.MessageMatch] = ("Match {court} · {when}", "{name}: {text}"),
        [PushTemplates.MessageClub] = ("{club}", "{text}"),
        [PushTemplates.Announcement] = ("{club}: {title}", "{text}"),
        [PushTemplates.AnnouncementUpdated] = ("{club}: {title}", "Updated · {text}"),
        [PushTemplates.MatchJoined] = ("Match {court} · {when}", "{name} joined the match ({count}/4)"),
        [PushTemplates.MatchLeft] = ("Match {court} · {when}", "{name} left the match ({count}/4)"),
        [PushTemplates.MatchFull] = ("Match complete!", "{court} · {when} · {club}"),
        [PushTemplates.MatchCancelled] = ("Match cancelled", "{court} · {when} · {club}"),
        [PushTemplates.MatchAdded] = ("You're in a match", "{court} · {when} · {club}"),
        [PushTemplates.MatchReminder] = ("Playing soon", "{court} · {when} · {club}"),
        [PushTemplates.MatchResult] = ("Result to confirm", "{winners} win {score} · {court} · {when}"),
        [PushTemplates.MatchResultDisputed] = ("Result contested", "{name} disagrees · {court} · {when}"),
        [PushTemplates.MatchResultConfirmed] = ("Result confirmed", "{winners} win {score} · {court} · {when}"),
        [PushTemplates.DocumentExpiring] = ("Document expiring", "{document} expires on {expires}: upload a new one"),
        [PushTemplates.DocumentApproved] = ("Document approved", "{club} approved: {document}"),
        [PushTemplates.DocumentRejected] = ("Document rejected", "{club} did not accept {document}. {reason}"),
    };

    public const int MaxBodyLength = 180;

    /// <summary>Document types as Documents sends them (its enum names).</summary>
    private static readonly Dictionary<string, (string It, string En)> DocumentNames = new(StringComparer.Ordinal)
    {
        ["MedicalCertificate"] = ("Certificato medico", "Medical certificate"),
        ["CompetitiveMedicalCertificate"] = ("Certificato medico agonistico", "Competitive medical certificate"),
        ["IdentityDocument"] = ("Documento d'identità", "Identity document"),
        ["Other"] = ("Documento", "Document"),
    };

    public static (string Title, string Body) Render(string template, string language, IReadOnlyDictionary<string, string> args)
    {
        ArgumentNullException.ThrowIfNull(args);
        bool english = language == "en";
        if (!(english ? En : It).TryGetValue(template, out var texts))
        {
            throw new ArgumentException($"Unknown push template '{template}'.", nameof(template));
        }

        var values = new Dictionary<string, string>(args, StringComparer.Ordinal);
        if (args.TryGetValue("date", out string? date) && DateOnly.TryParseExact(date, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out DateOnly day))
        {
            var culture = CultureInfo.GetCultureInfo(english ? "en-GB" : "it-IT");
            string when = day.ToString("ddd d MMM", culture);
            values["when"] = args.TryGetValue("time", out string? time) ? $"{when} {time}" : when;
        }

        // Documents: the type and the expiry date in the device's language.
        if (args.TryGetValue("document", out string? type) && DocumentNames.TryGetValue(type, out var names))
        {
            values["document"] = english ? names.En : names.It;
        }
        if (args.TryGetValue("expires", out string? expires) && DateOnly.TryParseExact(expires, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out DateOnly expiry))
        {
            values["expires"] = expiry.ToString(english ? "d MMM yyyy" : "d MMMM yyyy", CultureInfo.GetCultureInfo(english ? "en-GB" : "it-IT"));
        }

        string body = Fill(texts.Body, values).Trim();
        if (body.Length > MaxBodyLength) body = body[..MaxBodyLength] + "…";
        return (Fill(texts.Title, values), body);
    }

    private static string Fill(string text, IReadOnlyDictionary<string, string> values)
    {
        foreach (var (key, value) in values)
        {
            text = text.Replace("{" + key + "}", value, StringComparison.Ordinal);
        }
        return text;
    }
}
