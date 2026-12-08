#include "theme.hpp"
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QImageReader>
#include <QSet>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <cmath>

namespace {
double luminance(const QColor& color) {
    const auto linear = [](double channel) { return channel <= 0.04045 ? channel / 12.92 : std::pow((channel + 0.055) / 1.055, 2.4); };
    return 0.2126 * linear(color.redF()) + 0.7152 * linear(color.greenF()) + 0.0722 * linear(color.blueF());
}
double contrast(const QColor& a, const QColor& b) {
    const auto x = luminance(a), y = luminance(b);
    return (std::max(x, y) + 0.05) / (std::min(x, y) + 0.05);
}
QColor stateLayer(const QColor& fill, const QColor& ink, float opacity) {
    const auto mix = [opacity](float base, float layer) { return base + (layer - base) * opacity; };
    return QColor::fromRgbF(mix(fill.redF(), ink.redF()), mix(fill.greenF(), ink.greenF()), mix(fill.blueF(), ink.blueF()));
}
void image(const QString& path, const QColor& color) {
    QImage picture(64, 32, QImage::Format_ARGB32);
    picture.fill(color);
    QVERIFY(picture.save(path));
}
} // namespace
class ThemeTests : public QObject {
    Q_OBJECT
private slots:
    void palettesHaveUsableContrast_data() {
        QTest::addColumn<QString>("scheme");
        for (const auto* scheme : {"tonal-spot", "expressive", "vibrant", "neutral"})
            QTest::newRow(scheme) << QString::fromLatin1(scheme);
    }
    void palettesHaveUsableContrast() {
        QFETCH(QString, scheme);
        for (const auto* seed : {"#6750a4", "#0061a4", "#386a20", "#984061", "#000000", "#ffffff", "#ff0000", "#00ff00"}) {
            for (const bool dark : {false, true}) {
                const auto roles = ThemeController::palette(QColor(seed), dark, scheme);
                for (const auto* role : {"primary", "secondary", "tertiary", "primaryContainer", "secondaryContainer", "tertiaryContainer", "error", "errorContainer", "surface"}) {
                    const auto name = QString::fromLatin1(role);
                    auto on = name;
                    on[0] = on[0].toUpper();
                    on.prepend("on");
                    QVERIFY2(contrast(roles.value(name).value<QColor>(), roles.value(on).value<QColor>()) >= 4.5, qPrintable(name + ' ' + seed));
                }
                QVERIFY(contrast(roles.value("outline").value<QColor>(), roles.value("surface").value<QColor>()) >= 3.0);
                QVERIFY(contrast(roles.value("outline").value<QColor>(), roles.value("surfaceContainerLow").value<QColor>()) >= 3.0);
                QVERIFY(contrast(roles.value("primary").value<QColor>(), roles.value("surfaceContainer").value<QColor>()) >= 3.0);
                QVERIFY(contrast(roles.value("primary").value<QColor>(), roles.value("secondaryContainer").value<QColor>()) >= 3.0);
                QVERIFY(contrast(roles.value("onSurfaceVariant").value<QColor>(), roles.value("surface").value<QColor>()) >= 4.5);
                const auto row = roles.value("surfaceContainer").value<QColor>();
                const auto rowInk = roles.value("onSurface").value<QColor>();
                const auto metadata = roles.value("onSurfaceVariant").value<QColor>();
                for (const float opacity : {0.0F, 0.08F, 0.12F}) {
                    QVERIFY2(contrast(stateLayer(row, rowInk, opacity), metadata) >= 4.5, seed);
                }
                for (const auto& pair : {std::pair{"primary", "onPrimary"},
                                         std::pair{"secondaryContainer", "onSecondaryContainer"},
                                         std::pair{"surfaceContainerHigh", "onSurface"},
                                         std::pair{"surfaceContainerLow", "onSurface"}}) {
                    const auto fill = roles.value(pair.first).value<QColor>();
                    const auto ink = roles.value(pair.second).value<QColor>();
                    for (const float opacity : {0.08F, 0.12F}) {
                        QVERIFY2(contrast(stateLayer(fill, ink, opacity), ink) >= 4.5,
                                 qPrintable(QString("%1 %2 dark=%3").arg(pair.first, seed).arg(dark)));
                    }
                }
            }
        }
    }
    void imagesAreDeterministicAndTransparentFallsBack() {
        QImage picture(800, 160, QImage::Format_ARGB32);
        picture.fill(QColor("#124ecb"));
        const auto first = ThemeController::imageSeed(picture);
        for (int index = 0; index < 5; ++index) QCOMPARE(ThemeController::imageSeed(picture), first);
        picture.fill(Qt::transparent);
        QCOMPARE(ThemeController::imageSeed(picture), QColor("#6750a4"));
        picture.fill(Qt::gray);
        QCOMPARE(ThemeController::imageSeed(picture), QColor("#6750a4"));
    }
    void supportedDecoders_data() {
        QTest::addColumn<QByteArray>("format");
        for (const auto* type : {"png", "jpeg", "webp", "bmp"}) QTest::newRow(type) << QByteArray(type);
    }
    void supportedDecoders() {
        QFETCH(QByteArray, format);
        QTemporaryDir temp;
        QImage picture(32, 64, QImage::Format_RGB32);
        picture.fill(QColor("#1265bd"));
        const auto path = temp.filePath("sample." + format);
        QVERIFY2(picture.save(path, format.constData()), format.constData());
        const auto result = ThemeController::readImage(path);
        QVERIFY2(result.error.isEmpty(), qPrintable(result.error));
        QVERIFY(result.seed.isValid());
    }
    void rejectsUnavailableAndOversizedInput() {
        QTemporaryDir temp;
        QVERIFY(ThemeController::readImage(temp.filePath("missing.png")).retryable);
        QFile huge(temp.filePath("huge.png"));
        QVERIFY(huge.open(QIODevice::WriteOnly));
        QVERIFY(huge.resize(64 * 1024 * 1024 + 1));
        huge.close();
        const auto result = ThemeController::readImage(huge.fileName());
        QCOMPARE(result.error, QString("limits"));
        QVERIFY(!result.retryable);
        const auto large = temp.filePath("large.png");
        QImage tooManyPixels(8192, 4096, QImage::Format_Grayscale8);
        tooManyPixels.fill(Qt::black);
        QVERIFY(tooManyPixels.save(large));
        QCOMPARE(ThemeController::readImage(large).error, QString("limits"));
        const auto gif = temp.filePath("first-frame.gif");
        QFile gifFile(gif);
        QVERIFY(gifFile.open(QIODevice::WriteOnly));
        gifFile.write(QByteArray::fromBase64("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7"));
        gifFile.close();
        QVERIFY(ThemeController::readImage(gif).seed.isValid());
        QFile corrupt(temp.filePath("bad.png"));
        QVERIFY(corrupt.open(QIODevice::WriteOnly));
        corrupt.write("broken");
        corrupt.close();
        QVERIFY(!ThemeController::readImage(corrupt.fileName()).seed.isValid());
    }
    void retriesTransientDecodeWithoutFileChange() {
        QTemporaryDir temp;
        QVERIFY(QDir().mkpath(temp.filePath("pictures")));
        const auto path = temp.filePath("pictures/truncated.png");
        QFile truncated(path);
        QVERIFY(truncated.open(QIODevice::WriteOnly));
        truncated.write("not yet decodable");
        truncated.close();
        QSettings settings(temp.filePath("settings.ini"), QSettings::IniFormat);
        ThemeController theme(settings, "", nullptr, temp.filePath("desktop"));
        theme.setImagePath(path);
        QSignalSpy changed(&theme, &ThemeController::changed);
        QTest::qWait(1000);
        const auto before = changed.count();
        QTest::qWait(5500);
        QVERIFY2(changed.count() > before, "A transient decode failure must retry even without a file event");
    }
    void settingsAndLastPaletteSurviveRestart() {
        QTemporaryDir temp;
        const auto path = temp.filePath("settings.ini");
        {
            QSettings settings(path, QSettings::IniFormat);
            ThemeController theme(settings, "", nullptr, temp.filePath("desktop"));
            theme.setMode("light");
            theme.setCustomColor(QColor("#386a20"));
            theme.setReducedMotion(true);
            QTRY_COMPARE(theme.colors(), ThemeController::palette(QColor("#386a20"), false));
        }
        QSettings settings(path, QSettings::IniFormat);
        ThemeController theme(settings, "", nullptr, temp.filePath("desktop"));
        QCOMPARE(theme.mode(), QString("light"));
        QCOMPARE(theme.source(), QString("color"));
        QVERIFY(theme.reducedMotion());
        QCOMPARE(theme.colors(), ThemeController::palette(QColor("#386a20"), false));
        theme.setMode("nonsense");
        QCOMPARE(theme.mode(), QString("light"));
        theme.setCustomColor(QColor());
        QCOMPARE(theme.customColor(), QColor("#386a20"));
    }
    void schemeChangesUseTheExistingSeed() {
        QTemporaryDir temp;
        const auto imagePath = temp.filePath("palette.png");
        const QColor seed("#0061a4");
        image(imagePath, seed);
        const auto settingsPath = temp.filePath("settings.ini");
        QVariantMap neutral;
        {
            QSettings settings(settingsPath, QSettings::IniFormat);
            ThemeController theme(settings, "", nullptr, temp.filePath("desktop"));
            theme.setMode("light");
            theme.setImagePath(imagePath);
            QTRY_COMPARE(theme.colors(), ThemeController::palette(ThemeController::imageSeed(QImage(imagePath)), false));
            QTRY_VERIFY(!theme.analyzing());
            const auto tonal = theme.colors();
            QCOMPARE(theme.scheme(), QString("tonal-spot"));
            QSet<QRgb> primaries{tonal.value("primary").value<QColor>().rgba()};
            QSignalSpy changes(&theme, &ThemeController::changed);
            for (const auto* scheme : {"expressive", "vibrant", "neutral"}) {
                theme.setScheme(QString::fromLatin1(scheme));
                primaries.insert(theme.colors().value("primary").value<QColor>().rgba());
            }
            QCOMPARE(primaries.size(), 4);
            QTest::qWait(350);
            QCOMPARE(changes.count(), 3);
            QCOMPARE(theme.source(), QString("image"));
            QCOMPARE(theme.imagePath(), imagePath);
            QCOMPARE(theme.mode(), QString("light"));
            neutral = theme.colors();
        }
        QSettings settings(settingsPath, QSettings::IniFormat);
        ThemeController theme(settings, "", nullptr, temp.filePath("desktop"));
        QCOMPARE(theme.scheme(), QString("neutral"));
        QCOMPARE(theme.colors(), neutral);
        theme.setScheme("invalid");
        QCOMPARE(theme.scheme(), QString("tonal-spot"));
        QCOMPARE(theme.colors(), ThemeController::palette(ThemeController::imageSeed(QImage(imagePath)), false));
    }
    void newestImageWinsAndMissingRetainsPalette() {
        QTemporaryDir temp;
        QVERIFY(QDir().mkpath(temp.filePath("pictures")));
        const auto a = temp.filePath("pictures/a.png"), b = temp.filePath("pictures/b.png");
        image(a, QColor("#ff0000"));
        image(b, QColor("#00ff00"));
        QSettings settings(temp.filePath("settings.ini"), QSettings::IniFormat);
        ThemeController theme(settings, "", nullptr, temp.filePath("desktop"));
        theme.setMode("dark");
        theme.setImagePath(a);
        theme.setImagePath(b);
        const auto expected = ThemeController::palette(ThemeController::readImage(b).seed, true);
        QTRY_COMPARE(theme.colors(), expected);
        theme.setImagePath(temp.filePath("pictures/missing.png"));
        QTest::qWait(600);
        QCOMPARE(theme.colors(), expected);
        image(temp.filePath("pictures/missing.png"), QColor("#0044ff"));
        QTRY_COMPARE(theme.colors(), ThemeController::palette(ThemeController::readImage(temp.filePath("pictures/missing.png")).seed, true));
    }
#ifndef Q_OS_WIN
    void videoProbeIsCancelledOnTeardown() {
        QTemporaryDir temp;
        const auto tools = temp.filePath("tools");
        QVERIFY(QDir().mkpath(tools));
        const auto started = temp.filePath("started");
        QFile script(tools + "/ffprobe");
        QVERIFY(script.open(QIODevice::WriteOnly));
        script.write(("#!/bin/sh\necho ready > '" + started + "'\nexec /usr/bin/sleep 30\n").toUtf8());
        script.close();
        QVERIFY(script.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner));
        QFile video(temp.filePath("local.mp4"));
        QVERIFY(video.open(QIODevice::WriteOnly));
        video.write("fixture");
        video.close();
        QSettings settings(temp.filePath("settings.ini"), QSettings::IniFormat);
        auto theme = std::make_unique<ThemeController>(settings, tools, nullptr, temp.filePath("desktop"));
        theme->setImagePath(video.fileName());
        QTRY_VERIFY(QFileInfo::exists(started));
        QElapsedTimer elapsed;
        elapsed.start();
        theme.reset();
        QVERIFY2(elapsed.elapsed() < 2000, "Superseded video probes must not wait for the full process timeout");
    }
    void videoWallpaperSymlinkUpdatesToImage() {
        QTemporaryDir temp;
        const auto root = temp.filePath("desktop"), tools = temp.filePath("tools");
        QVERIFY(QDir().mkpath(root));
        QVERIFY(QDir().mkpath(tools));
        const auto frame = temp.filePath("frame.png"), picture = temp.filePath("picture.png");
        image(frame, QColor("#ef3211"));
        image(picture, QColor("#14ba56"));
        const auto calls = temp.filePath("calls");
        for (const auto& name : {QString("ffprobe"), QString("ffmpeg")}) {
            QFile script(tools + "/" + name);
            QVERIFY(script.open(QIODevice::WriteOnly));
            const auto output = name == "ffprobe" ? "echo '{\"streams\":[{\"width\":16,\"height\":16}]}'" : "/usr/bin/cat '" + frame + "'";
            script.write(("#!/bin/sh\necho " + name + " >> '" + calls + "'\n" + output + "\n").toUtf8());
            script.close();
            QVERIFY(script.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner));
        }
        QFile video(temp.filePath("video.mp4"));
        QVERIFY(video.open(QIODevice::WriteOnly));
        video.write("fixture");
        video.close();
        QVERIFY(QFile::link(video.fileName(), root + "/background"));
        QSettings settings(temp.filePath("settings.ini"), QSettings::IniFormat);
        ThemeController theme(settings, tools, nullptr, root);
        theme.setMode("light");
        const auto expected = ThemeController::palette(ThemeController::readImage(frame).seed, false);
        QTRY_COMPARE(theme.colors(), expected);
        QFile log(calls);
        QVERIFY(log.open(QIODevice::ReadOnly));
        const auto invocations = log.readAll();
        QVERIFY(invocations.contains("ffprobe\n") && invocations.contains("ffmpeg\n"));
        QVERIFY(QFile::remove(root + "/background"));
        QVERIFY(QFile::link(picture, root + "/background"));
        QTRY_COMPARE(theme.colors(), ThemeController::palette(ThemeController::readImage(picture).seed, false));
    }
    void wallpaperSymlinkReplacementAndTargetChanges() {
        QTemporaryDir temp;
        const auto root = temp.filePath("desktop");
        QVERIFY(QDir().mkpath(root + "/theme"));
        image(root + "/theme/a.png", QColor("#ef3211"));
        image(root + "/theme/b.png", QColor("#14ba56"));
        QVERIFY(QFile::link(root + "/theme/a.png", root + "/background"));
        QSettings settings(temp.filePath("settings.ini"), QSettings::IniFormat);
        ThemeController theme(settings, "", nullptr, root);
        theme.setMode("light");
        QTRY_COMPARE(theme.colors(), ThemeController::palette(ThemeController::readImage(root + "/theme/a.png").seed, false));
        QVERIFY(QFile::remove(root + "/background"));
        QVERIFY(QFile::link(root + "/theme/b.png", root + "/background"));
        QTRY_COMPARE(theme.colors(), ThemeController::palette(ThemeController::readImage(root + "/theme/b.png").seed, false));
        image(root + "/theme/b.png", QColor("#652add"));
        QTRY_COMPARE(theme.colors(), ThemeController::palette(ThemeController::readImage(root + "/theme/b.png").seed, false));
    }
#endif
};
int main(int argc, char** argv) {
    QGuiApplication app(argc, argv);
    ThemeTests tests;
    return QTest::qExec(&tests, argc, argv);
}
#include "test_theme.moc"
