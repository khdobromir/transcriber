#include "backend.hpp"
#include <QGuiApplication>
#include <QClipboard>
#include <QCryptographicHash>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQuickStyle>
#include <QTemporaryDir>
#include <QDir>
#include <QFile>
#include <QTest>
#include <QSignalSpy>
#include <QPalette>
#include <QPainterPath>
#include <QRawFont>
#include <QScopeGuard>
#include <QtQml/qqmlextensionplugin.h>
#include <algorithm>
#include <cmath>

// NOLINTNEXTLINE(bugprone-throwing-static-initialization): Qt requires this generated registration before QML engine startup.
Q_IMPORT_QML_PLUGIN(TranscribePlugin)
class QmlTests : public QObject {
    Q_OBJECT
private slots:
    void minimumWindowAndPalettes_data() {
        QTest::addColumn<bool>("dark");
        QTest::addColumn<QString>("language");
        QTest::newRow("light-ru") << false << QString("ru");
        QTest::newRow("dark-ru") << true << QString("ru");
        QTest::newRow("light-en") << false << QString("en");
        QTest::newRow("dark-en") << true << QString("en");
    }
    void minimumWindowAndPalettes() {
        QFETCH(bool, dark);
        QFETCH(QString, language);
        const auto previous = QGuiApplication::palette();
        const auto restore = qScopeGuard([previous] { QGuiApplication::setPalette(previous); });
        QPalette palette;
        const auto background = dark ? QColor("#202020") : QColor("#f0f0f0"), foreground = dark ? QColor("#eeeeee") : QColor("#111111");
        for (const auto role : {QPalette::Window, QPalette::Base, QPalette::Button}) palette.setColor(role, background);
        for (const auto role : {QPalette::WindowText, QPalette::Text, QPalette::ButtonText}) palette.setColor(role, foreground);
        QGuiApplication::setPalette(palette);
        QTemporaryDir temp;
        Backend backend({"missing", temp.path() + "/settings.ini", temp.path() + "/data"});
        backend.initializeLanguage();
        backend.language()->setSelection(language);
        backend.theme()->setMode(dark ? "dark" : "light");
        backend.theme()->setCustomColor(QColor("#6750a4"));
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError>& errors) { for (const auto& error : errors) warnings.append(error.toString()); });
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(720, 420);
        auto* source = window->findChild<QQuickItem*>("sourceInput");
        QVERIFY(source);
        const auto font = QRawFont::fromFont(source->property("font").value<QFont>());
        QCOMPARE(font.familyName(), QString("Roboto Flex"));
        QVERIFY(font.supportsCharacter(U'A'));
        QVERIFY(font.supportsCharacter(U'ё'));
        source->setProperty("text", QString(1024, QChar(0x044f)));
        source->forceActiveFocus();
        QTRY_VERIFY(source->hasActiveFocus());
        QTest::keyClick(window, Qt::Key_Tab);
        QTest::keyClick(window, Qt::Key_Backtab);
        QTRY_VERIFY(source->hasActiveFocus());
        const auto position = source->mapToScene(QPointF{});
        QVERIFY(position.x() >= 0);
        QVERIFY(position.x() + source->width() <= window->width());
        const auto screenshot = window->grabWindow();
        QVERIFY(!screenshot.isNull());
        const auto artifact = qEnvironmentVariable("TRANSCRIBE_GUI_VISUAL_DIRECTORY");
        if (!artifact.isEmpty()) {
            QVERIFY(QDir().mkpath(artifact));
            QVERIFY(screenshot.save(artifact + "/" + language + (dark ? "-dark.png" : "-light.png")));
        }
        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    }
    void responsiveNavigationAndThemePreserveDraft() {
        QTemporaryDir temp;
        const auto firstResult = temp.filePath("seminar");
        const auto secondResult = temp.filePath("interview");
        Backend::Readers readers;
        readers.history = [&](const auto&, const auto&, const auto&, const auto&) {
            return QVector<HistoryRow>{{"Семинар о городской среде", "completed", "medium", firstResult, "2026-12-07T14:30:00"},
                                       {"Перемещённая запись", "completed", "small", temp.filePath("moved"), {}, false},
                                       {"Interview — Étude на двух языках", "interrupted", "turbo", secondResult, "2026-12-05T12:00:00"}};
        };
        Backend backend({"missing", temp.path() + "/settings.ini", temp.path() + "/data"}, std::move(readers));
        backend.initializeLanguage();
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlApplicationEngine::warnings, this, [&](const QList<QQmlError>& errors) {
            for (const auto& error : errors) warnings.append(error.toString());
        });
        connect(backend.language(), &LanguageController::changed, &engine, &QQmlEngine::retranslate);
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        auto* source = window->findChild<QQuickItem*>("sourceInput");
        auto* reader = window->findChild<QQuickItem*>("transcriptScroll");
        QVERIFY(source && reader);
        auto* navigation = window->findChild<QQuickItem*>("navigationTabs");
        QVERIFY(navigation);
        const QSize wideSize(1400, 800);
        // Set the native tracking limit explicitly on small Windows CI displays.
        window->setMaximumSize(wideSize);
        window->resize(720, 420);
        QTRY_COMPARE(backend.history()->rowCount(), 3);
        navigation->setProperty("currentIndex", 1);
        auto* history = window->findChild<QQuickItem*>("historyList");
        QVERIFY(history);
        history->forceActiveFocus();
        QTRY_VERIFY(history->hasActiveFocus());
        QCOMPARE(history->property("currentIndex").toInt(), 0);
        QTest::keyClick(window, Qt::Key_Down);
        QCOMPARE(history->property("currentIndex").toInt(), 1);
        QTest::keyClick(window, Qt::Key_Return);
        QVERIFY(backend.resultDirectory().isEmpty());
        QTest::keyClick(window, Qt::Key_Down);
        QCOMPARE(history->property("currentIndex").toInt(), 2);
        QTest::keyClick(window, Qt::Key_Return);
        QCOMPARE(backend.resultDirectory(), secondResult);
        QCOMPARE(navigation->property("currentIndex").toInt(), 0);
        QTRY_VERIFY(window->activeFocusItem() && window->activeFocusItem()->objectName() == "transcriptText");
        QTRY_VERIFY(reader->mapToScene(QPointF{}).y() < window->height());
        const auto artifact = qEnvironmentVariable("TRANSCRIBE_GUI_VISUAL_DIRECTORY");
        if (!artifact.isEmpty()) {
            window->resize(1120, 780);
            navigation->setProperty("currentIndex", 1);
            QTest::qWait(20);
            QVERIFY(QDir().mkpath(artifact));
            QVERIFY(window->grabWindow().save(artifact + "/history-selection.png"));
        }
        backend.viewResult({});
        source->setProperty("text", QString("Draft лекция 😀"));
        QCOMPARE(backend.draft().value("source").toString(), QString("Draft лекция 😀"));
        backend.setDraftValue("output", QStringLiteral("Transcriptions"));
        for (const auto* language : {"ru", "en"}) {
            backend.language()->setSelection(language);
            for (const auto* mode : {"light", "dark"}) {
                backend.theme()->setMode(mode);
                backend.theme()->setCustomColor(QColor("#0061a4"));
                for (const auto size :
                     {QSize(720, 420), QSize(967, 540), QSize(968, 540), QSize(1119, 780), QSize(1120, 780), wideSize, QSize(720, 420)}) {
                    window->resize(size);
                    QTest::qWait(20);
                    QCOMPARE(window->size(), size);
                    QCOMPARE(window->property("expandedNavigation").toBool(), size.width() >= 1120);
                    for (int page = 0; page < 4; ++page) {
                        navigation->setProperty("currentIndex", page);
                        QTest::qWait(20);
                        QCOMPARE(window->findChild<QQuickItem*>("sourceInput"), source);
                        QCOMPARE(source->property("text").toString(), QString("Draft лекция 😀"));
                        if (page == 0) {
                            const auto sourceRight = source->mapToScene(QPointF(source->width(), 0)).x();
                            const auto readerLeft = reader->mapToScene(QPointF{}).x();
                            const bool sideBySide = readerLeft > sourceRight;
                            QCOMPARE(sideBySide, size.width() >= 968);
                            if (sideBySide) {
                                QVERIFY(reader->height() > 260);
                            }
                        }
                        if (!artifact.isEmpty()) {
                            QVERIFY(QDir().mkpath(artifact));
                            const auto name = QString("/%1-%2-%3x%4-page%5.png").arg(language, mode).arg(size.width()).arg(size.height()).arg(page);
                            QVERIFY(window->grabWindow().save(artifact + name));
                        }
                    }
                }
            }
        }
        backend.theme()->setReducedMotion(true);
        QVERIFY(backend.theme()->reducedMotion());
        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    }
    void materialComponentStates() {
        QTemporaryDir temp;
        Backend backend({"missing", temp.path() + "/settings.ini", temp.path() + "/data"});
        backend.theme()->setCustomColor(QColor("#6750a4"));
        QQmlApplicationEngine engine;
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(QFileInfo(GUI_QML_SOURCE).absolutePath() + "/ComponentGallery.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        auto* button = window->findChild<QQuickItem*>("probeButton");
        QVERIFY(button);
        const QRawFont symbols(QStringLiteral(":/fonts/MaterialSymbolsRounded.ttf"), 24);
        QCOMPARE(symbols.familyName(), QString("Material Symbols Rounded"));
        for (const auto glyph : {U'\ue8d2', U'\ue8b3', U'\ue53b', U'\ue8b8'}) QVERIFY(symbols.supportsCharacter(glyph));
        const auto labelFont = button->property("font").value<QFont>();
        const auto weight = QFont::Tag("wght");
        QCOMPARE(labelFont.variableAxisValue(weight), 550.0F);
#ifdef Q_OS_LINUX
        auto normalFont = labelFont;
        normalFont.setVariableAxis(weight, 400.0F);
        const auto normal = QRawFont::fromFont(normalFont);
        const auto emphasized = QRawFont::fromFont(labelFont);
        QCOMPARE(emphasized.familyName(), QString("Roboto Flex"));
        const auto glyph = emphasized.glyphIndexesForString(QStringLiteral("M")).first();
        QVERIFY(glyph != 0);
        QVERIFY(emphasized.pathForGlyph(glyph) != normal.pathForGlyph(glyph));
#endif
        auto* buttonShape = button->property("background").value<QQuickItem*>();
        QVERIFY(buttonShape);
        const auto restingRadius = buttonShape->property("radius").toReal();
        auto* field = window->findChild<QQuickItem*>("probeField");
        QVERIFY(field);
        auto* toggle = window->findChild<QQuickItem*>("probeSwitch");
        QVERIFY(toggle);
        for (const auto* mode : {"light", "dark"}) {
            backend.theme()->setMode(mode);
            for (const bool reduced : {false, true}) {
                backend.theme()->setReducedMotion(reduced);
                field->forceActiveFocus();
                QVERIFY(field->hasActiveFocus());
                QMetaObject::invokeMethod(field, "selectAll");
                QCOMPARE(field->property("selectedTextColor").value<QColor>(), backend.theme()->colors().value("onPrimary").value<QColor>());
                button->forceActiveFocus();
                const auto point = button->mapToScene(QPointF(button->width() / 2, button->height() / 2)).toPoint();
                QTest::mouseMove(window, point);
                QTest::mousePress(window, Qt::LeftButton, Qt::NoModifier, point);
                QVERIFY(button->property("down").toBool());
                if (reduced) {
                    QVERIFY(buttonShape->property("radius").toReal() < restingRadius);
                } else {
                    QTRY_VERIFY(buttonShape->property("radius").toReal() < restingRadius);
                }
                QTest::mouseRelease(window, Qt::LeftButton, Qt::NoModifier, point);
                toggle->forceActiveFocus();
                QTest::keyClick(window, Qt::Key_Space);
                QTest::qWait(200);
                QCOMPARE(buttonShape->property("radius").toReal(), restingRadius);
                const auto artifact = qEnvironmentVariable("TRANSCRIBE_GUI_VISUAL_DIRECTORY");
                if (!artifact.isEmpty()) {
                    QVERIFY(QDir().mkpath(artifact));
                    QVERIFY(window->grabWindow().save(artifact + QString("/components-%1-%2.png").arg(mode).arg(reduced)));
                }
            }
        }
        auto* progress = window->findChild<QQuickItem*>("probeProgress");
        QVERIFY(progress);
        auto* indicator = progress->findChild<QQuickItem*>("progressIndicator");
        QVERIFY(indicator);
        backend.theme()->setReducedMotion(false);
        progress->setProperty("indeterminate", true);
        const auto initialX = indicator->x();
        QTRY_VERIFY(std::abs(indicator->x() - initialX) > 2);
        const auto artifact = qEnvironmentVariable("TRANSCRIBE_GUI_VISUAL_DIRECTORY");
        if (!artifact.isEmpty()) QVERIFY(window->grabWindow().save(artifact + "/progress-sweep.png"));
        backend.theme()->setReducedMotion(true);
        QCOMPARE(indicator->x() + indicator->width() / 2, progress->width() / 2);
        const auto staticX = indicator->x();
        QTest::qWait(100);
        QCOMPARE(indicator->x(), staticX);
        if (!artifact.isEmpty()) QVERIFY(window->grabWindow().save(artifact + "/progress-reduced.png"));
        backend.theme()->setReducedMotion(false);
        QTRY_VERIFY(std::abs(indicator->x() - staticX) > 2);
        progress->setVisible(false);
        const auto hiddenX = indicator->x();
        QTest::qWait(100);
        QCOMPARE(indicator->x(), hiddenX);
        progress->setVisible(true);
        backend.theme()->setReducedMotion(true);
        progress->setProperty("value", 0.25);
        progress->setProperty("indeterminate", false);
        QCOMPARE(indicator->x(), 0.0);
        QCOMPARE(indicator->width(), progress->width() / 4);

        const auto frames = qEnvironmentVariable("TRANSCRIBE_GUI_MOTION_DIRECTORY");
        if (!frames.isEmpty()) {
            QVERIFY(QDir().mkpath(frames));
            int frame = 0;
            const auto record = [&](int count) {
                for (int i = 0; i < count; ++i) {
                    QTest::qWait(42);
                    const auto name = QString("/%1.bmp").arg(frame++, 4, 10, QChar('0'));
                    if (!window->grabWindow().save(frames + name)) return false;
                }
                return true;
            };
            const auto point = button->mapToScene(QPointF(button->width() / 2, button->height() / 2)).toPoint();
            backend.theme()->setMode("light");
            backend.theme()->setReducedMotion(false);
            progress->setProperty("indeterminate", true);
            QTest::mouseMove(window, point);
            QVERIFY(record(10));
            QTest::mousePress(window, Qt::LeftButton, Qt::NoModifier, point);
            QVERIFY(record(10));
            QTest::mouseRelease(window, Qt::LeftButton, Qt::NoModifier, point);
            QVERIFY(record(10));
            auto* choices = window->findChild<QQuickItem*>("probeChoices");
            QVERIFY(choices);
            const auto options = choices->childItems();
            const auto current = std::find_if(options.begin(), options.end(), [](const auto* item) { return item->property("checked").toBool(); });
            QVERIFY(current != options.end());
            (*current)->forceActiveFocus();
            QTest::keyClick(window, Qt::Key_Right);
            QVERIFY(record(16));
            toggle->forceActiveFocus();
            QTest::keyClick(window, Qt::Key_Space);
            QVERIFY(record(16));
            backend.theme()->setReducedMotion(true);
            QVERIFY(record(14));
        }
    }
    void appearanceSchemesPreserveState() {
        QTemporaryDir temp;
        const auto result = temp.filePath("demo");
        QVERIFY(QDir().mkpath(result + "/transcripts"));
        const QByteArray sample = QStringLiteral(
                                      "Семинар о городской среде\n\n"
                                      "Сегодня сравним, как освещение и материалы влияют на восприятие пространства.\n\n"
                                      "Research notes: compare the same street in daylight and after sunset.")
                                      .toUtf8();
        QFile transcript(result + "/transcripts/transcript.txt");
        QVERIFY(transcript.open(QIODevice::WriteOnly));
        QCOMPARE(transcript.write(sample), sample.size());
        transcript.close();
        QFile manifest(result + "/result.json");
        QVERIFY(manifest.open(QIODevice::WriteOnly));
        const QByteArray metadata = R"({"version":1,"status":"completed","model":"medium"})";
        QCOMPARE(manifest.write(metadata), metadata.size());
        manifest.close();
        const auto settingsPath = temp.filePath("settings.ini");
        {
            QSettings settings(settingsPath, QSettings::IniFormat);
            settings.setValue("output", temp.path());
        }
        Backend backend({"missing", settingsPath, temp.filePath("data")});
        backend.initializeLanguage();
        backend.language()->setSelection("ru");
        backend.theme()->setCustomColor(QColor("#6750a4"));
        QTRY_COMPARE(backend.history()->statusFor(result), QString("completed"));
        backend.viewResult(result);
        QTRY_COMPARE(backend.transcript(), QString::fromUtf8(sample));
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError>& errors) {
            for (const auto& error : errors) warnings.append(error.toString());
        });
        connect(backend.language(), &LanguageController::changed, &engine, &QQmlEngine::retranslate);
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        auto* source = window->findChild<QQuickItem*>("sourceInput");
        auto* reader = window->findChild<QQuickItem*>("transcriptText");
        auto* nav = window->findChild<QQuickItem*>("navigationTabs");
        auto* picker = window->findChild<QQuickItem*>("themeSchemePicker");
        QVERIFY(source && reader && nav && picker);
        source->setProperty("text", QStringLiteral("Запись семинара.wav"));
        backend.setDraftValue("output", QStringLiteral("Transcriptions"));
        QVERIFY(QMetaObject::invokeMethod(reader, "select", Q_ARG(int, 0), Q_ARG(int, 7)));
        const auto selection = reader->property("selectedText").toString();
        QVERIFY(!selection.isEmpty());
        nav->setProperty("currentIndex", 3);
        picker->forceActiveFocus();
        QTRY_VERIFY(picker->hasActiveFocus());
        auto* modes = window->findChild<QQuickItem*>("themeModePicker");
        QVERIFY(modes);
        QTest::keyClick(window, Qt::Key_Backtab);
        QTRY_VERIFY(modes->isAncestorOf(window->activeFocusItem()));
        QCOMPARE(backend.theme()->mode(), QString("system"));
        QTest::keyClick(window, Qt::Key_Right);
        QCOMPARE(backend.theme()->mode(), QString("light"));
        QTest::keyClick(window, Qt::Key_Tab);
        QTRY_VERIFY(picker->hasActiveFocus());
        QTest::keyClick(window, Qt::Key_Down);
        QTRY_COMPARE(backend.theme()->scheme(), QString("expressive"));
        QTRY_COMPARE(picker->property("displayText").toString(), QString("Выразительная"));
        backend.language()->setSelection("en");
        QTRY_COMPARE(picker->property("displayText").toString(), QString("Expressive"));
        QCOMPARE(backend.theme()->scheme(), QString("expressive"));
        backend.language()->setSelection("ru");
        nav->setProperty("currentIndex", 0);
        const auto artifact = qEnvironmentVariable("TRANSCRIBE_GUI_VISUAL_DIRECTORY");
        for (const auto* mode : {"light", "dark"}) {
            backend.theme()->setMode(QString::fromLatin1(mode));
            for (const auto* scheme : {"tonal-spot", "expressive", "vibrant", "neutral"}) {
                backend.theme()->setScheme(QString::fromLatin1(scheme));
                QTRY_COMPARE(window->color(), backend.theme()->colors().value("surface").value<QColor>());
                QCOMPARE(picker->property("currentValue").toString(), backend.theme()->scheme());
                QCOMPARE(source->property("text").toString(), QString("Запись семинара.wav"));
                QCOMPARE(backend.resultDirectory(), result);
                QCOMPARE(reader->property("selectedText").toString(), selection);
                if (!artifact.isEmpty()) {
                    QVERIFY(QDir().mkpath(artifact));
                    const auto name = QString("/%1-%2.png").arg(scheme, mode);
                    QVERIFY(window->grabWindow().save(artifact + name));
                }
            }
        }
        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    }
    void liveLanguagePreservesWindowAndMessages() {
        QTemporaryDir temp;
        Backend backend({"missing", temp.path() + "/settings.ini", temp.path() + "/data"});
        backend.initializeLanguage();
        backend.language()->setSelection("ru");
        QQmlApplicationEngine engine;
        connect(backend.language(), &LanguageController::changed, &engine, &QQmlEngine::retranslate);
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        auto* source = window->findChild<QQuickItem*>("sourceInput");
        QVERIFY(source);
        auto* picker = window->findChild<QQuickItem*>("languagePicker");
        QVERIFY(picker);
        source->setProperty("text", "Лекция %1 😀");
        source->forceActiveFocus();
        QTRY_VERIFY(source->hasActiveFocus());
        backend.openTaskResult(); // A cached application-owned diagnostic.
        QVERIFY(backend.taskOpenError().contains("Каталог"));
        backend.history()->replace({{"Лекция 😀", "completed", "medium", temp.path(), "2026-10-12", true}});
        QSignalSpy historyChanged(backend.history(), &QAbstractItemModel::dataChanged);
        backend.language()->setSelection("en");
        QTRY_COMPARE(source->property("placeholderText").toString(), QString("Paste a URL or select a file"));
        QCOMPARE(backend.status(), QString("No task started"));
        QCOMPARE(backend.taskOpenError(), QString("The result directory has not been created yet"));
        QCOMPARE(backend.history()->data(backend.history()->index(0), HistoryModel::Status).toString(), QString("Completed"));
        QCOMPARE(source->property("text").toString(), QString("Лекция %1 😀"));
        QVERIFY(source->hasActiveFocus());
        QCOMPARE(historyChanged.count(), 1);
        QCOMPARE(picker->property("currentIndex").toInt(), 2);
        auto* recognitionPicker = window->findChild<QQuickItem*>("recognitionLanguagePicker");
        QVERIFY(recognitionPicker);
        QTRY_COMPARE(recognitionPicker->property("text").toString(), QString("Russian"));
        recognitionPicker->forceActiveFocus();
        QTest::keyClick(window, Qt::Key_Space);
        auto* search = window->findChild<QQuickItem*>("recognitionLanguageSearch");
        auto* results = window->findChild<QQuickItem*>("recognitionLanguageResults");
        QVERIFY(search && results);
        QTRY_VERIFY(search->hasActiveFocus());
        QCOMPARE(results->property("count").toInt(), 101);
        search->setProperty("text", QString("no-language-xx"));
        QTRY_COMPARE(results->property("count").toInt(), 0);
        QTest::keyClick(window, Qt::Key_Return);
        QVERIFY(search->hasActiveFocus());
        QCOMPARE(backend.draft().value("recognitionLanguage").toString(), QString("ru"));
        search->setProperty("text", QString("немецкий"));
        QTRY_COMPARE(results->property("count").toInt(), 1);
        QTest::keyClick(window, Qt::Key_Return);
        QTRY_COMPARE(backend.draft().value("recognitionLanguage").toString(), QString("de"));
        QCOMPARE(recognitionPicker->property("text").toString(), QString("German"));
        QTRY_VERIFY(recognitionPicker->hasActiveFocus());
        QTest::keyClick(window, Qt::Key_Space);
        QTRY_VERIFY(search->hasActiveFocus());
        search->setProperty("text", QString("en"));
        QTRY_VERIFY(results->property("count").toInt() > 0);
        QTest::keyClick(window, Qt::Key_Return);
        QTRY_COMPARE(backend.draft().value("recognitionLanguage").toString(), QString("en"));
        backend.language()->setSelection("ru");
        QTRY_COMPARE(recognitionPicker->property("text").toString(), QString("Английский"));
        QTRY_COMPARE(source->property("placeholderText").toString(), QString("Вставьте URL или выберите файл"));
        QVERIFY(backend.taskOpenError().contains("Каталог"));
        QCOMPARE(source->property("text").toString(), QString("Лекция %1 😀"));
    }
    void windowLoadsAndKeyboardFocusWorks() {
        QTest::failOnWarning("QQuickItem: Cannot set activeFocusOnTab to false once item is the active focus item.");
        QTemporaryDir temp;
        QSettings settings(temp.path() + "/settings.ini", QSettings::IniFormat);
        settings.setValue("output", temp.path() + "/results");
        settings.sync();
        Backend backend({"/missing-backend", temp.path() + "/settings.ini", temp.path() + "/data"});
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError>& errors) { for (const auto& error : errors) warnings.append(error.toString()); });
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join('\n')));
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        auto* source = window->findChild<QQuickItem*>("sourceInput");
        QVERIFY(source);
        source->forceActiveFocus();
        QTRY_VERIFY(source->hasActiveFocus());
        QTest::keyClick(window, Qt::Key_Tab);
        QVERIFY(window->activeFocusItem() != source);
        QTest::keyClick(window, Qt::Key_Backtab);
        QTRY_VERIFY(source->hasActiveFocus());
        auto* models = window->findChild<QQuickItem*>("modelPicker");
        QVERIFY(models);
        QTest::keyClick(window, Qt::Key_Tab);
        QTest::keyClick(window, Qt::Key_Tab);
        QTRY_VERIFY(models == window->activeFocusItem() || models->isAncestorOf(window->activeFocusItem()));
        QCOMPARE(backend.draft().value("model").toString(), QString("medium"));
        auto* medium = window->activeFocusItem();
        const auto mediumWidth = medium->width();
        QTest::keyClick(window, Qt::Key_Right);
        QTRY_COMPARE_WITH_TIMEOUT(backend.draft().value("model").toString(), QString("turbo"), 500);
        QVERIFY(window->activeFocusItem()->property("checked").toBool());
        QVERIFY(!medium->property("checked").toBool());
        QCOMPARE(medium->width(), mediumWidth);
        QTest::keyClick(window, Qt::Key_Right);
        QCOMPARE(backend.draft().value("model").toString(), QString("small"));
        QTest::keyClick(window, Qt::Key_End);
        QCOMPARE(backend.draft().value("model").toString(), QString("turbo"));
        QTest::keyClick(window, Qt::Key_Home);
        QCOMPARE(backend.draft().value("model").toString(), QString("small"));
        QTest::keyClick(window, Qt::Key_Tab);
        QTRY_VERIFY(window->activeFocusItem() && window->activeFocusItem()->objectName() == "recognitionLanguagePicker");
        QTest::keyClick(window, Qt::Key_Backtab);
        QVERIFY(models->isAncestorOf(window->activeFocusItem()));
        QCOMPARE(window->activeFocusItem()->property("text").toString(), QString("small"));
        const auto mediumPoint = medium->mapToScene(QPointF(mediumWidth / 2, medium->height() / 2)).toPoint();
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, mediumPoint);
        QCOMPARE(backend.draft().value("model").toString(), QString("medium"));
        backend.history()->replace({{"<b>Лекция 😀</b>", "interrupted", "medium", temp.path(), "2026-10-04", true}});
        auto* tabs = window->findChild<QQuickItem*>("navigationTabs");
        QVERIFY(tabs);
        tabs->setProperty("currentIndex", 1);
        QTest::qWait(50);
        tabs->setProperty("currentIndex", 2);
        QTest::qWait(50);
        window->resize(720, 420);
        QTest::qWait(50);
        tabs->setProperty("currentIndex", 0);
        window->resize(1040, 820);
        QTest::qWait(100);
        const auto screenshot = window->grabWindow();
        QVERIFY(!screenshot.isNull());
        const auto requested = qEnvironmentVariable("TRANSCRIBE_GUI_PREVIEW");
        if (!requested.isEmpty()) QVERIFY(screenshot.save(requested));
        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
    }
    void closingModelInstallationIsAsynchronous() {
        QTemporaryDir temp;
        const auto root = temp.path() + "/data";
        QDir().mkpath(root);
        transcribe::FileLock lock(transcribe::utf8_path((root + "/.install.lock").toUtf8().toStdString()));
        Backend backend({"missing", temp.path() + "/settings.ini", root, {{"medium", "ggml-model.bin", "http://127.0.0.1:1/model", QByteArray(64, '0')}}});
        QQmlApplicationEngine engine;
        QSignalSpy quit(&engine, &QQmlEngine::quit);
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        backend.downloadModel("medium");
        QVERIFY(backend.modelBusy());
        QCOMPARE(backend.modelProgress(), -1.0);
        auto* progress = window->findChild<QQuickItem*>("operationProgress");
        QVERIFY(progress);
        QTRY_VERIFY_WITH_TIMEOUT(progress->property("indeterminate").toBool(), 500);
        window->close();
        auto* confirmation = window->findChild<QObject*>("closeConfirmation");
        QVERIFY(confirmation);
        QTRY_VERIFY(confirmation->property("visible").toBool());
        QVERIFY(quit.isEmpty());
        auto* cancel = window->findChild<QObject*>("cancelCloseButton");
        QVERIFY(cancel);
        QVERIFY(QMetaObject::invokeMethod(cancel, "clicked"));
        QTRY_VERIFY_WITH_TIMEOUT(!backend.active(), 3000);
        QTRY_VERIFY(!quit.isEmpty());
        QVERIFY(backend.error().isEmpty());
        QVERIFY(backend.modelStatus().contains(QStringLiteral("отменена")));
    }
    void closingAfterOperationSettles() {
        QTemporaryDir temp;
        QVERIFY(temp.isValid());
        const auto root = temp.path() + "/data";
        QVERIFY(QDir().mkpath(root + "/models"));
        const QByteArray payload("model fixture");
        QFile model(root + "/models/ggml-model.bin");
        QVERIFY(model.open(QIODevice::WriteOnly));
        QCOMPARE(model.write(payload), payload.size());
        model.close();
        auto lock = std::make_unique<transcribe::FileLock>(transcribe::utf8_path((root + "/.install.lock").toUtf8().toStdString()));
        Backend backend({"missing", temp.path() + "/settings.ini", root, {{"medium", "ggml-model.bin", "http://127.0.0.1:1/model", QCryptographicHash::hash(payload, QCryptographicHash::Sha256).toHex()}}});
        QQmlApplicationEngine engine;
        QSignalSpy quit(&engine, &QQmlEngine::quit);
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        backend.downloadModel("medium");
        QVERIFY(backend.active());
        window->close();
        auto* confirmation = window->findChild<QObject*>("closeConfirmation");
        QVERIFY(confirmation);
        QTRY_VERIFY(confirmation->property("visible").toBool());
        lock.reset();
        QTRY_VERIFY_WITH_TIMEOUT(!backend.active(), 3000);
        QCOMPARE(backend.modelStatus(), QString("Модель готова"));
        QVERIFY(backend.error().isEmpty());
        QVERIFY(confirmation->property("visible").toBool());
        QVERIFY(window->isVisible());
        QVERIFY(quit.isEmpty());
        QSignalSpy changed(&backend, &Backend::changed);
        auto* cancel = window->findChild<QObject*>("cancelCloseButton");
        QVERIFY(cancel);
        QVERIFY(QMetaObject::invokeMethod(cancel, "clicked"));
        QCOMPARE(quit.size(), 1);
        QVERIFY(changed.isEmpty());
        QVERIFY(!confirmation->property("visible").toBool());
    }
    void closingActiveTaskRequiresConfirmation() {
        QTemporaryDir temp;
        const auto root = temp.path() + "/data";
        const auto put = [](const QString& path) {
            QDir().mkpath(QFileInfo(path).absolutePath());
            QFile file(path);
            if (!file.open(QIODevice::WriteOnly) || file.write("fixture") < 0) qFatal("close fixture failed");
            file.close();
            QFile::setPermissions(path, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
        };
        put(root + "/whisper.cpp/build/bin/whisper-cli"
#ifdef Q_OS_WIN
                   ".exe"
#endif
        );
        put(root + "/models/ggml-medium-q5_0.bin");
        put(root + "/models/ggml-silero-v6.2.0.bin");
        put(temp.path() + "/input.wav");
        QSettings settings(temp.path() + "/settings.ini", QSettings::IniFormat);
        settings.setValue("output", temp.path() + "/results");
        settings.sync();
        Backend backend({TEST_GUI_HELPER, temp.path() + "/settings.ini", root});
        QQmlApplicationEngine engine;
        QSignalSpy quit(&engine, &QQmlEngine::quit);
        engine.setInitialProperties({{"backend", QVariant::fromValue(&backend)}});
        engine.load(QUrl::fromLocalFile(GUI_QML_SOURCE));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        QVERIFY(window);
        qputenv("TRANSCRIBE_TEST_MODE", "cancel");
        backend.start(temp.path() + "/input.wav", {{"output", temp.path() + "/results"}});
        QTRY_VERIFY_WITH_TIMEOUT(!backend.resultDirectory().isEmpty(), 3000);
        window->close();
        auto* confirmation = window->findChild<QObject*>("closeConfirmation");
        QVERIFY(confirmation);
        QTRY_VERIFY(confirmation->property("visible").toBool());
        QVERIFY(window->isVisible());
        auto* stay = window->findChild<QObject*>("stayButton");
        QVERIFY(stay);
        QVERIFY(QMetaObject::invokeMethod(stay, "clicked"));
        QTRY_VERIFY(!confirmation->property("visible").toBool());
        QVERIFY(backend.busy());
        QVERIFY(quit.isEmpty());
        window->close();
        QTRY_VERIFY(confirmation->property("visible").toBool());
        auto* cancel = window->findChild<QObject*>("cancelCloseButton");
        QVERIFY(cancel);
        QVERIFY(QMetaObject::invokeMethod(cancel, "clicked"));
        QTRY_VERIFY_WITH_TIMEOUT(!backend.busy(), 3000);
        QTRY_VERIFY(!quit.isEmpty());
        QCOMPARE(backend.status(), QString("Прервано"));
        QVERIFY(QFile::exists(backend.resultDirectory() + "/transcripts/transcript.txt"));
        QVERIFY(QDir(backend.resultDirectory() + "/audio").exists());
    }
};
int main(int argc, char** argv) {
    QQuickStyle::setStyle("Material");
    QGuiApplication app(argc, argv);
    QmlTests test;
    return QTest::qExec(&test, argc, argv);
}
#include "test_qml.moc"
