using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using Google.Apis.Auth.OAuth2;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace FSH.Modules.Push.Services;

public enum PushResult
{
    Sent,
    /// <summary>The token is no longer valid (app uninstalled, token rotated): forget it.</summary>
    InvalidToken,
    Failed
}

public interface IPushSender
{
    Task<PushResult> SendAsync(string token, string title, string body, IReadOnlyDictionary<string, string> data, CancellationToken cancellationToken);
}

/// <summary>
/// Firebase Cloud Messaging, when <c>Push:FirebaseCredentialsPath</c> points to a service account key file;
/// otherwise every push is only written to the log (development without Firebase).
/// </summary>
public sealed partial class PushSender : IPushSender
{
    public const string ChannelId = "nopqueue";

    private readonly ILogger<PushSender> _logger;
    private readonly FirebaseMessaging? _messaging;

    public PushSender(IConfiguration configuration, ILogger<PushSender> logger)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        _logger = logger;
        string? path = configuration["Push:FirebaseCredentialsPath"];
        if (!string.IsNullOrWhiteSpace(path) && File.Exists(path))
        {
            FirebaseApp app = FirebaseApp.GetInstance(ChannelId) ?? FirebaseApp.Create(
                new AppOptions { Credential = CredentialFactory.FromFile<ServiceAccountCredential>(path).ToGoogleCredential() },
                ChannelId);
            _messaging = FirebaseMessaging.GetMessaging(app);
        }
    }

    public bool IsConfigured => _messaging is not null;

    public async Task<PushResult> SendAsync(
        string token,
        string title,
        string body,
        IReadOnlyDictionary<string, string> data,
        CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(data);
        if (_messaging is null)
        {
            LogNotSent(title, body);
            return PushResult.Sent;
        }

        // The app registers its Firebase Installation ID (firebase_messaging register/onRegistered):
        // the direct-send target that replaced registration tokens.
        var message = new Message
        {
            Fid = token,
            Notification = new Notification { Title = title, Body = body },
            Data = data.ToDictionary(kv => kv.Key, kv => kv.Value),
            Android = new AndroidConfig
            {
                Priority = Priority.High,
            },
        };
        try
        {
            await _messaging.SendAsync(message, cancellationToken).ConfigureAwait(false);
            return PushResult.Sent;
        }
        catch (FirebaseMessagingException ex) when (ex.MessagingErrorCode is MessagingErrorCode.Unregistered or MessagingErrorCode.InvalidArgument)
        {
            return PushResult.InvalidToken;
        }
        catch (FirebaseMessagingException ex)
        {
            LogFailed(ex, ex.MessagingErrorCode?.ToString() ?? "unknown");
            return PushResult.Failed;
        }
    }

    [LoggerMessage(Level = LogLevel.Information, Message = "[Push] Firebase not configured, not sent: {Title} — {Body}")]
    private partial void LogNotSent(string title, string body);

    [LoggerMessage(Level = LogLevel.Warning, Message = "[Push] send failed ({Code})")]
    private partial void LogFailed(Exception exception, string code);
}
