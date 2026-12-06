#pragma once
#include <span>
#include <string_view>

namespace transcribe {
inline constexpr char default_recognition_language[] = "ru";

struct RecognitionLanguage {
    std::string_view code, en, ru;
};

std::span<const RecognitionLanguage> recognition_languages();
int recognition_language_id(std::string_view code);
bool valid_recognition_language(std::string_view code);
} // namespace transcribe
