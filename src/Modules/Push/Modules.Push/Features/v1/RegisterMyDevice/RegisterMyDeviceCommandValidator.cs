using FluentValidation;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Domain;

namespace FSH.Modules.Push.Features.v1.RegisterMyDevice;

public sealed class RegisterMyDeviceCommandValidator : AbstractValidator<RegisterMyDeviceCommand>
{
    public RegisterMyDeviceCommandValidator()
    {
        RuleFor(x => x.Token).NotEmpty().MaximumLength(PushDevice.MaxTokenLength);
        RuleFor(x => x.Platform).NotEmpty().MaximumLength(16);
        RuleFor(x => x.Language).NotEmpty().MaximumLength(8);
    }
}
