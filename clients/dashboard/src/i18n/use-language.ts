import { useTranslation } from "react-i18next";
import { SUPPORTED_LANGUAGES, type SupportedLanguage } from "@/i18n";

/** Thin wrapper over react-i18next's instance — mirrors useTheme()'s
 *  shape so the two settings read the same way at call sites. */
export function useLanguage() {
  const { i18n } = useTranslation();
  const language = (SUPPORTED_LANGUAGES as readonly string[]).includes(i18n.language)
    ? (i18n.language as SupportedLanguage)
    : "en";
  const setLanguage = (next: SupportedLanguage) => {
    void i18n.changeLanguage(next);
  };
  return { language, setLanguage };
}
