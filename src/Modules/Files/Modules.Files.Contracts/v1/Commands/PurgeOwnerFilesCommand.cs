using Mediator;

namespace FSH.Modules.Files.Contracts.v1.Commands;

/// <summary>
/// In-process, for other modules: removes at once, bytes included, every file of an owner. No HTTP endpoint
/// and no caller checks: unlike <see cref="DeleteFileCommand"/> nothing waits in the trash (a deleted account).
/// </summary>
public sealed record PurgeOwnerFilesCommand(string OwnerType, Guid OwnerId) : ICommand<Unit>;
