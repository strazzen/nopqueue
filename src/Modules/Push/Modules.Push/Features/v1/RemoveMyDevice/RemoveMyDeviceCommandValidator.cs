using FluentValidation;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Domain;

namespace FSH.Modules.Push.Features.v1.RemoveMyDevice;

public sealed class RemoveMyDeviceCommandValidator : AbstractValidator<RemoveMyDeviceCommand>
{
    public RemoveMyDeviceCommandValidator()
    {
        RuleFor(x => x.Token).NotEmpty().MaximumLength(PushDevice.MaxTokenLength);
    }
}
