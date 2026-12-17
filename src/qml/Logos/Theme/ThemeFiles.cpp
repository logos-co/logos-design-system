#include "ThemeFiles.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRandomGenerator>

#ifdef Q_OS_WIN
#include <io.h>
#else
#include <cerrno>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#endif

const QString Logos::ThemeFiles::installingPrefix = QStringLiteral(".installing-");
const QString Logos::ThemeFiles::removingPrefix = QStringLiteral(".removing-");
const QString Logos::ThemeFiles::replacingPrefix = QStringLiteral(".replacing-");

QByteArray Logos::ThemeFiles::read(const QString& path, qint64 maxBytes, bool followLink,
                                   Problem* problem)
{
    *problem = Problem::None;
    // A Qt resource is in the binary: nothing to guard, and the system
    // can't open it.
    if (path.startsWith(QLatin1Char(':'))) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly)) {
            *problem = Problem::Unreadable;
            return {};
        }
        return file.read(maxBytes + 1);
    }
    QByteArray data;
#ifdef Q_OS_WIN
    const QFileInfo info(path);
    if (!followLink && info.isSymLink()) {
        *problem = Problem::Link;
        return {};
    }
    if (!info.exists()) {
        *problem = Problem::Unreadable;
        return {};
    }
    if (!info.isFile()) {
        *problem = Problem::NotRegular;
        return {};
    }
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        *problem = Problem::Unreadable;
        return {};
    }
    data = file.read(maxBytes + 1);
#else
    const int flags = O_RDONLY | O_NONBLOCK | O_CLOEXEC | (followLink ? 0 : O_NOFOLLOW);
    const int fd = ::open(QFile::encodeName(path).constData(), flags);
    if (fd < 0) {
        *problem = errno == ELOOP ? Problem::Link : Problem::Unreadable;
        return {};
    }
    struct stat st {};
    if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) {
        ::close(fd);
        *problem = Problem::NotRegular;
        return {};
    }
    char buffer[16 * 1024];
    while (data.size() <= maxBytes) {
        const ssize_t n = ::read(fd, buffer, sizeof buffer);
        if (n < 0 && errno == EINTR)
            continue;
        if (n < 0) {
            ::close(fd);
            *problem = Problem::Unreadable;
            return {};
        }
        if (n == 0)
            break;
        data.append(buffer, n);
    }
    ::close(fd);
    data.truncate(maxBytes + 1);
#endif
    return data;
}

QString Logos::ThemeFiles::describe(Problem problem)
{
    switch (problem) {
    case Problem::None:       return {};
    case Problem::Unreadable: return QStringLiteral("missing or unreadable");
    case Problem::NotRegular: return QStringLiteral("not a regular file");
    case Problem::Link:       return QStringLiteral("a link");
    }
    return {};
}

bool Logos::ThemeFiles::sync(QFile& file)
{
#ifdef Q_OS_WIN
    return ::_commit(file.handle()) == 0;
#else
    return ::fsync(file.handle()) == 0;
#endif
}

QString Logos::ThemeFiles::hiddenName(const QString& dir, const QString& prefix)
{
    return dir + QLatin1Char('/') + prefix
           + QString::number(QRandomGenerator::system()->generate64(), 16);
}

QString Logos::ThemeFiles::replacedName(const QString& dir, const QString& id)
{
    return hiddenName(dir, replacingPrefix) + QLatin1Char('-') + id;
}

bool Logos::ThemeFiles::isLink(const QFileInfo& info)
{
    return info.isSymLink() || info.isJunction();
}

bool Logos::ThemeFiles::removeHidden(const QString& path)
{
    const QFileInfo info(path);
    if (Logos::ThemeFiles::isLink(info) || !info.isDir())
        return QFile::remove(path) || QDir().rmdir(path);
#ifdef Q_OS_WIN
    const auto entries = QDir(path).entryInfoList(
        QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot);
    for (const QFileInfo& entry : entries) {
        if (Logos::ThemeFiles::isLink(entry)) {
            if (!QFile::remove(entry.filePath()))
                QDir().rmdir(entry.filePath());
        } else if (!entry.isDir()) {
            QFile::remove(entry.filePath());
        }
    }
    return QDir().rmdir(path);
#else
    const QByteArray name = QFile::encodeName(path);
    const int fd = ::open(name.constData(), O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0)
        return false;
    DIR* dir = ::fdopendir(::dup(fd));
    if (dir) {
        while (const dirent* e = ::readdir(dir)) {
            if (::strcmp(e->d_name, ".") != 0 && ::strcmp(e->d_name, "..") != 0)
                ::unlinkat(fd, e->d_name, 0);   // a folder inside fails and stays
        }
        ::closedir(dir);
    }
    ::close(fd);
    // rmdir doesn't follow a link either.
    return ::rmdir(name.constData()) == 0;
#endif
}

bool Logos::ThemeFiles::remove(const QString& path)
{
    const QString aside = hiddenName(QFileInfo(path).absolutePath(), removingPrefix);
    if (!QDir().rename(path, aside))
        return false;
    removeHidden(aside);
    return true;
}

void Logos::ThemeFiles::removeLeftovers(const QString& dir)
{
    const auto named = [&dir](const QStringList& prefixes) {
        QStringList globs;
        for (const QString& prefix : prefixes)
            globs << prefix + QLatin1Char('*');
        return QDir(dir).entryList(globs, QDir::AllEntries | QDir::Hidden | QDir::System
                                              | QDir::NoDotAndDotDot);
    };
    // Its new version, in an .installing- folder, is deleted below. One that
    // can't be put back now is kept for the next start.
    QStringList kept;
    for (const QString& name : named({ replacingPrefix })) {
        const QString rest = name.mid(replacingPrefix.size());
        const int dash = rest.indexOf(QLatin1Char('-'));
        const QString id = dash > 0 ? rest.mid(dash + 1) : QString();
        const QFileInfo aside(dir + QLatin1Char('/') + name), there(dir + QLatin1Char('/') + id);
        if (!id.isEmpty() && !id.startsWith(QLatin1Char('.')) && !isLink(aside) && aside.isDir()
            && !isLink(there) && !there.exists() && !QDir().rename(aside.filePath(), there.filePath()))
            kept << name;
    }
    for (const QString& name : named({ installingPrefix, removingPrefix, replacingPrefix }))
        if (!kept.contains(name))
            removeHidden(dir + QLatin1Char('/') + name);
}
