using FluentValidation;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Domain;

namespace FSH.Modules.Push.Features.v1.UpdateMyPushPreferences;

public sealed class UpdateMyPushPreferencesCommandValidator : AbstractValidator<UpdateMyPushPreferencesCommand>
{
    public UpdateMyPushPreferencesCommandValidator()
    {
        // Switches: nothing to validate beyond the types.
    }
}
