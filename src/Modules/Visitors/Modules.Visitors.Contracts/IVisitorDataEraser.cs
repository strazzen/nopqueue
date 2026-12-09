namespace FSH.Modules.Visitors.Contracts;

/// <summary>
/// Implemented by every module holding data about a visitor, so Visitors can erase it when the visitor
/// deletes the account. Runs without a signed-in caller (the link of the web page) and must be safe to
/// run again: a deletion stopped halfway is simply repeated. A new module with visitor data registers one.
/// </summary>
public interface IVisitorDataEraser
{
    Task EraseAsync(Guid visitorUserId, CancellationToken cancellationToken = default);
}
