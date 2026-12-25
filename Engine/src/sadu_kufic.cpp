#include "sadu.h"
namespace ar::sadu {
bool kufic_covers(const std::string&) { return false; }
Path kufic_title(const std::string& t) { return thread_text(t, 100, 0, 0, 700); }
}  // namespace ar::sadu
