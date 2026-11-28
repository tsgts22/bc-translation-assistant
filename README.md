# Business Central Translation Assistant

Business Central Translation Assistant is an AL extension for Microsoft Dynamics 365 Business Central that helps developers and consultants manage, maintain, and automate translations of Business Central extensions.

The application provides a centralized translation management workflow with XLF import and export, translation glossary, AI-powered translations, translation review, and extension deployment integration.

The solution is designed to simplify localization workflows, reduce repetitive manual translation work, and maintain consistent translations across multiple applications and languages.

## Features

- Translation application management.
- XLF translation file import and export.
- Centralized translation entries management.
- Automatic synchronization of obsolete translation entries.
- Translation status tracking.
- Translation glossary with predefined terminology.
- AI-powered translations using OpenAI and Google Gemini.
- Configurable AI confidence threshold.
- Automatic translation after successful XLF import.
- Manual AI translation.
- AI translation review for uncertain results.
- Translation context preservation.
- Translation logs and error tracking.
- Extension deployment status tracking.
- Automated translation import after extension deployment.
- Configurable application and translation settings.

## Getting Started

To start using the application, configure the translation settings, register the extensions you want to translate, and import their XLF translation files.

The following sections describe the main configuration and translation workflow.

## Translation Setup

Translation Setup contains the global configuration used by the application.

Available settings include:

- Target Language Code – the default target language used by the translation workflow.
- Auto Import – enables automatic XLF import after a successful extension deployment.
- Auto Translate – enables automatic translation using the Translation Glossary and the configured AI provider after a successful XLF import.
- AI Provider – selects the AI translation provider.
- AI API Key – stores the credentials for the selected provider.
- AI Confidence Threshold – defines the minimum confidence score required to automatically accept an AI translation.
- Log Retention Days – defines how long translation logs are retained.
- Deployment Retention Days – defines how long deployment records are retained.

![TranslationSetup](docs/TranslationSetup.png)

## Language Configuration

Business Central languages must have a corresponding XLF language code configured.

The Translation XLF Code field is used to identify the language in XLF files.

The configured language codes are used during XLF import and export to identify the source and target languages.

![LanguageConfiguration](docs/LanguageConfiguration.png)

## Translation Applications

Translation Applications represent the Business Central extensions managed by the application.

Each translation application contains:

- App ID
- Application Name
- Publisher
- Version
- Source Language Code

Applications can be registered and managed independently, allowing translations for multiple Business Central extensions to be maintained in one place.

![TranslationApps](docs/TranslationApps.png)
![TranslationAppCard](docs/TranslationAppCard.png)

## XLF Import

The application supports importing XLIFF (XLF) translation files.

To import translations:
1. Open the Translation Apps page.
2. Select the Import XLF action.
3. Select the XLF file to import.
4. Choose whether to create a new Translation Application or use an existing one.
5. If you choose New Application, provide the application details. If you choose Existing Application, select the required application from the list.
6. The application validates the file and its language configuration.
7. Translation units are imported into Translation Entries.
8. Existing entries are updated, and new entries are created.
9. Obsolete entries are synchronized.

The import process matches translation entries using the Application ID, Translation Unit ID, and target Language Code.

Existing translations are preserved when the source text has not changed.

When the source text changes, the previous translation is cleared and the entry is marked as Pending.

![XLFImportWindow](docs/XLFImportWindow.png)
![XLFImport](docs/XLFImport.png)

## Translation Entries

Translation Entries are the central storage for all translation units.

Each entry contains:

- Application ID
- Translation Unit ID
- Source Text
- Target Text
- Language Code
- Translation Status
- AI Score
- AI Suggestion
- XLF Context
- Obsolete indicator

Entries can be reviewed and maintained directly in Business Central.

The available translation statuses include:

| Status | Description |
|---|---|
| Pending | Translation is not yet available |
| Translated | Translation is available and accepted |
| Needs Review | AI translation requires manual review |
| Failed | Translation processing failed |

Obsolete entries are retained in the database rather than physically deleted.

![TranslationEntries](docs/TranslationEntries.png)

## Translate Duplicates

The application can automatically reuse existing translations for entries with matching source text within the same Translation Application and target language.

The Translate Duplicates action:

1. Finds existing translations, including obsolete entries, that can be used as translation sources.
2. Identifies entries with matching source text, ignoring leading and trailing spaces and differences in letter case.
3. Copies existing translations to matching active entries where the Target Text is empty.
4. Marks entries as Translated when a single translation is available.
5. Marks entries as Needs Review when multiple different translations exist, using the first available translation.
6. Updates translation application statistics after processing.

Existing translations are never overwritten, and obsolete entries are used only as translation sources, not modified.

This functionality reuses translations within the same application and language without making external AI API calls.

![TranslateDuplicates](docs/TranslateDuplicates.png)

## Translate from Another Project

The application allows users to reuse existing translations from another Translation Application.

To translate entries from another project:

1. Open the Translation Entries page for the target application.
2. Select the Translate from Another Project action.
3. Select the source Translation Application from the list.
4. The application finds matching translations in the selected source application using the target language configured in Translation Setup.
5. Empty target translations in the current application are populated with the available translations.
6. Translation application statistics are updated.

Existing target translations are not overwritten.

This functionality helps reuse translations across multiple applications and reduces repetitive manual translation work without making external AI API calls.

![TranslateFromAnotherProject](docs/TranslateFromAnotherProject.png)

## Translation Glossary

The Translation Glossary stores predefined translations for frequently used terms.

Glossary translations are applied before AI translation, helping maintain consistent terminology across applications.

When a matching glossary entry is found, its predefined translation is applied directly without sending that entry to the AI provider.

![TranslationGlossary](docs/TranslationGlossary.png)

## AI Translation

The application supports AI-powered translations using:

- OpenAI
- Google Gemini

AI translation can be triggered automatically after a successful XLF import or manually by the user.

The translation workflow processes eligible entries in batches and uses the configured AI provider, source and target languages, application information,  and available translation context.

The AI confidence threshold determines whether a translation can be automatically accepted.

Translation results are handled as follows:

| Result | Description |
|---|---|
| Translated | The AI result meets the configured confidence threshold and is accepted |
| Needs Review | The result requires manual review; the suggestion and confidence score are stored separately |
| Failed | A technical error occurred during translation |

Glossary translations are applied before AI processing.

AI-generated translations are not automatically accepted when their confidence score is below the configured threshold.

![AITranlationResult](docs/AITranlationResult.png)
![AITranlation](docs/AITranlation.png)

## Translation Review

AI translations that do not meet the configured confidence threshold are marked as Needs Review.

For these entries:

- The AI suggestion is stored separately.
- The AI confidence score is saved.
- The Target Text remains empty until the translation is reviewed and accepted.
- The user can review and enter the final translation.

This allows uncertain translations to be checked manually instead of automatically accepting potentially incorrect results.

![TranslationReview](docs/TranslationReview.png)

## XLF Export

Translated entries can be exported back into XLF files.

The export process generates an XLF file containing the translations maintained in the application.

The exported file can then be used in the Business Central extension localization workflow.

Translation context is also preserved during export.

![XLFExport](docs/XLFExport.png)

# Extension Deployment

The application integrates with Business Central extension deployment status tracking.

Deployment operations are stored in the Translation Deployment table and processed asynchronously.

The deployment workflow:

1. Tracks extension deployment operations.
2. Checks deployment status through Business Central.
3. Processes completed deployment operations.
4. Retrieves the deployed extension package.
5. Extracts available XLF resources.
6. Imports translations into the application.
7. Updates translation application statistics and logs.
8. Triggers automatic translation when configured.

## Translation Logs

Translation Logs provide information about translation and import operations.

They help track processing results, identify failures, and investigate issues.

The logs contain information about the operation, status, processing timestamps, and error details when applicable.

# Disclaimer

AI-generated translations may require manual review.

Confidence scores represent the AI provider's estimated confidence and do not guarantee translation accuracy.

Always review uncertain translations before exporting or deploying them.