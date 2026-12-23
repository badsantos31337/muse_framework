# Rules for Muse Framework and its consumers. Syntax: ../diff_rules.cmake
# Every rule here comes from review comments or a follow-up fix; add the link.

set(_cpp "\\.(h|hpp|cpp|mm)$")
set(_header "\\.(h|hpp)$")
set(_untidy "(^|/)(thirdparty|third_party|3rdparty|kddockwidgets|_deps)/|^au3/")

# dev-docs CodeGuidelines
muse_rule(pragma-once error "new headers use #pragma once"
    FILES "${_header}" NOT_FILES "${_untidy}"
    NEW_FILE_HAS "^#pragma once")

# dev-docs adr/00112, muse_framework#507
muse_rule(header-static warning "non-trivial static in a header: return a function-local static instead (dev-docs ADR 00112)"
    FILES "${_header}" NOT_FILES "${_untidy}|/tests/" CODE_ONLY
    LINE "^(static|inline|static inline|inline static|const|static const|inline const|inline static const|static inline const) *(const +)?(muse::)?(std::(string|vector|map|set|unordered_map|unordered_set|list)|QString|QStringList|QList|QMap|QHash|String|StringList|ByteArray|io::path_t)[ <][^(]*(=|{)"
    NOT_LINE "constexpr|\\(")

# Leftovers, about 15 comments in each app in five months
muse_rule(leftover warning "leftover from development?"
    FILES "\\.(h|hpp|cpp|mm|qml|js)$" NOT_FILES "${_untidy}"
    LINE "(TEMPORARY|DO NOT MERGE|DONOTMERGE|XXX REMOVE|^[ \t]*(qDebug|std::cout|std::cerr|console\\.log)[ (<]|^[ \t]*//[ \t]*(if|for|while|return|const|auto|LOG[EWID])[ (].*[;{][ \t]*$)")
