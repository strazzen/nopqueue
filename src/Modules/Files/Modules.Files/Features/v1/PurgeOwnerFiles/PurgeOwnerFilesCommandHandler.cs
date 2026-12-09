using FSH.Framework.Storage.Services;
using FSH.Modules.Files.Contracts.v1.Commands;
using FSH.Modules.Files.Data;
using Mediator;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Files.Features.v1.PurgeOwnerFiles;

public sealed class PurgeOwnerFilesCommandHandler(FilesDbContext db, IStorageService storage)
    : ICommandHandler<PurgeOwnerFilesCommand, Unit>
{
    public async ValueTask<Unit> Handle(PurgeOwnerFilesCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);

        // Trashed files too: their bytes are still in the storage.
        var files = await db.FileAssets
            .IgnoreQueryFilters()
            .Where(f => f.OwnerType == command.OwnerType && f.OwnerId == command.OwnerId)
            .ToListAsync(cancellationToken)
            .ConfigureAwait(false);

        foreach (var file in files)
        {
            await storage.RemoveAsync(file.StorageKey, cancellationToken).ConfigureAwait(false);
        }

        await db.FileAssets
            .IgnoreQueryFilters()
            .Where(f => f.OwnerType == command.OwnerType && f.OwnerId == command.OwnerId)
            .ExecuteDeleteAsync(cancellationToken)
            .ConfigureAwait(false);
        return Unit.Value;
    }
}
