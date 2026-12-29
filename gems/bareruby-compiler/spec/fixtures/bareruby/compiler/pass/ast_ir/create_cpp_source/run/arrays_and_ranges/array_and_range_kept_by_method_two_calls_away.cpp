#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "array.hpp"

namespace BareRuby::aot {
struct Strip_1;
struct Range_2;
struct Object {};
struct Strip_1 {
  ::BareRuby::Array<int32_t>* levels{};
  ::BareRuby::aot::Range_2* limits{};
};
struct Range_2 {
  int32_t begin{};
  int32_t end{};
  bool exclude_end{};
};
::BareRuby::aot::Strip_1* new_3(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
int32_t length_4(::BareRuby::Array<int32_t>*);
int32_t end_5(::BareRuby::aot::Range_2*);
void initialize_6(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
void store_7(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
int32_t size_8(::BareRuby::aot::Strip_1*);
int32_t last_9(::BareRuby::aot::Strip_1*);
::BareRuby::aot::Strip_1* new_3(::BareRuby::aot::Strip_1* region_10, ::BareRuby::ArrayRegion<int32_t, 2>* region_11, ::BareRuby::aot::Range_2* region_12) {
  *region_10 = ::BareRuby::aot::Strip_1{};
  ::BareRuby::aot::initialize_6(region_10, region_11, region_12);
  return region_10;
}
int32_t length_4(::BareRuby::Array<int32_t>* self_13) {
  return self_13->length;
}
int32_t end_5(::BareRuby::aot::Range_2* self_14) {
  return self_14->end;
}
void initialize_6(::BareRuby::aot::Strip_1* self_15, ::BareRuby::ArrayRegion<int32_t, 2>* region_16, ::BareRuby::aot::Range_2* region_17) {
  ::BareRuby::aot::store_7(self_15, region_16, region_17);
}
void store_7(::BareRuby::aot::Strip_1* self_18, ::BareRuby::ArrayRegion<int32_t, 2>* region_19, ::BareRuby::aot::Range_2* region_20) {
  self_18->levels = region_19->assign({1, 2});
  self_18->limits = &(*region_20 = ::BareRuby::aot::Range_2{0, 9, false});
}
int32_t size_8(::BareRuby::aot::Strip_1* self_21) {
  ::BareRuby::Array<int32_t>* arg_22{};
  return (arg_22 = self_21->levels, (arg_22 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::length_4(arg_22));
}
int32_t last_9(::BareRuby::aot::Strip_1* self_23) {
  ::BareRuby::aot::Range_2* arg_24{};
  return (arg_24 = self_23->limits, (arg_24 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::end_5(arg_24));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_25{&main_object};
    ::BareRuby::aot::Strip_1* strip_26{};
    int32_t a_27{};
    int32_t b_28{};
    ::BareRuby::aot::Strip_1 region_29{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_30{};
    ::BareRuby::aot::Range_2 region_31{};
    strip_26 = ::BareRuby::aot::new_3(&region_29, &region_30, &region_31);
    a_27 = ::BareRuby::aot::size_8(strip_26);
    b_28 = ::BareRuby::aot::last_9(strip_26);
  }
}
