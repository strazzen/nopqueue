using FluentValidation;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;

namespace FSH.Modules.Queues.Features.v1;

internal static class QueuesValidationRules
{
    public static IRuleBuilderOptions<T, string> MustBeTimeZone<T>(this IRuleBuilder<T, string> rule) =>
        rule.NotEmpty().Must(QueueClock.IsKnownTimeZone).WithMessage("Unknown time zone.");

    public static IRuleBuilderOptions<T, double?> MustBeLatitude<T>(this IRuleBuilder<T, double?> rule) =>
        rule.InclusiveBetween(-90, 90);

    public static IRuleBuilderOptions<T, double?> MustBeLongitude<T>(this IRuleBuilder<T, double?> rule) =>
        rule.InclusiveBetween(-180, 180);

    public static IRuleBuilderOptions<T, string> MustBeServiceCode<T>(this IRuleBuilder<T, string> rule) =>
        rule.NotEmpty().MaximumLength(QueueService.MaxCodeLength).Matches("^[A-Za-z]+$").WithMessage("Use 1-2 letters.");

    public static IRuleBuilderOptions<T, DeviceSettingsDto> MustBeDeviceSettings<T>(this IRuleBuilder<T, DeviceSettingsDto> rule) =>
        rule.NotNull()
            .Must(s => s.VoiceRepeat is >= 1 and <= Device.MaxVoiceRepeat).WithMessage("Repeat the call 1 to 3 times.")
            .Must(s => !string.IsNullOrWhiteSpace(s.VoiceLanguage) && s.VoiceLanguage.Length <= 10).WithMessage("Voice language required (e.g. it-IT).")
            .Must(s => s.CounterIds is not null && s.ServiceIds is not null).WithMessage("Counter and service lists required (empty = all).");
}
