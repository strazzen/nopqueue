using FluentValidation;
using FSH.Modules.Files.Contracts.v1.Commands;

namespace FSH.Modules.Files.Features.v1.PurgeOwnerFiles;

public sealed class PurgeOwnerFilesCommandValidator : AbstractValidator<PurgeOwnerFilesCommand>
{
    public PurgeOwnerFilesCommandValidator()
    {
        RuleFor(x => x.OwnerType).NotEmpty();
        RuleFor(x => x.OwnerId).NotEmpty();
    }
}
