using FluentValidation;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Domain;

namespace FSH.Modules.Push.Features.v1.SendPush;

public sealed class SendPushCommandValidator : AbstractValidator<SendPushCommand>
{
    public SendPushCommandValidator()
    {
        RuleFor(x => x.Template).NotEmpty();
        RuleFor(x => x.Category).IsInEnum();
    }
}
