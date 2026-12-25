// Parts of Skia this app never uses: serialized pictures, image filters. The empty bodies keep the library small.
#include "include/core/SkFlattenable.h"
#include "include/core/SkImageFilter.h"
#include "include/effects/SkImageFilters.h"
void SkFlattenable::PrivateInitializer::InitEffects() {}
void SkFlattenable::PrivateInitializer::InitImageFilters() {}
void SkFlattenable::RegisterFlattenablesIfNeeded() {}
sk_sp<SkImageFilter> SkImageFilters::Blend(SkBlendMode, sk_sp<SkImageFilter>, sk_sp<SkImageFilter>, const CropRect&) { return nullptr; }
sk_sp<SkImageFilter> SkImageFilters::Blur(SkScalar, SkScalar, SkTileMode, sk_sp<SkImageFilter>, const CropRect&) { return nullptr; }
#if defined(__x86_64__)
namespace SkOpts { void Init_ml3() {} }   // the test machine uses the plain SSE2 code
#endif
