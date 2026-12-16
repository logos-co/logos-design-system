#pragma once

#include <QByteArray>
#include <QFile>
#include <QFileInfo>
#include <QString>

// Reading and replacing theme files where other code running as the user may
// swap a file for a link or a FIFO between a check and its use. Internal: not
// installed with the public headers.
namespace Logos::ThemeFiles {

enum class Problem { None, Unreadable, NotRegular, Link };

// At most `maxBytes` + 1 bytes of a regular file (the caller refuses more),
// without waiting: a FIFO or a device is refused, not read. With
// `followLink` false a link is refused too. Empty, with `problem` set, if it
// can't be read.
QByteArray read(const QString& path, qint64 maxBytes, bool followLink, Problem* problem);
// For a log: "missing or unreadable", "not a regular file", "a link".
QString describe(Problem problem);

// Writes what `file` holds through to the disk.
bool sync(QFile& file);

// A new hidden name in `dir` starting with `prefix`, for a folder that is
// being built or deleted. Hidden names are never themes.
QString hiddenName(const QString& dir, const QString& prefix);

extern const QString installingPrefix;
extern const QString removingPrefix;

// A symlink, or on Windows also a junction, which QFileInfo calls a folder.
bool isLink(const QFileInfo& info);

// Takes `path`, a theme's folder or a link, away: renamed to a hidden name
// beside it, so it is no longer a theme, then deleted without following a
// link or going into a folder inside it (a theme's folder holds files only).
// True once it is renamed; what can't be deleted is left for
// removeLeftovers().
bool remove(const QString& path);

// Deletes what an install or a remove that stopped half way left in `dir`.
void removeLeftovers(const QString& dir);

} // namespace Logos::ThemeFiles
