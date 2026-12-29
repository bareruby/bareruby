#include <cstdint>
#include "nilable.hpp"
#include "array.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> number{};
};
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t);
int32_t length_3(::BareRuby::Array<int32_t>*);
int32_t length_4(::BareRuby::Array<bool>*);
int32_t initialize_5(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_6, int32_t forwarded_7) {
  *region_6 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_5(region_6, forwarded_7);
  return region_6;
}
int32_t length_3(::BareRuby::Array<int32_t>* self_8) {
  return self_8->length;
}
int32_t length_4(::BareRuby::Array<bool>* self_9) {
  return self_9->length;
}
int32_t initialize_5(::BareRuby::aot::Pin_1* self_10, int32_t number_11) {
  return (self_10->number = ::BareRuby::Nilable<int32_t>{true, number_11}).value;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_12{&main_object};
    ::BareRuby::Array<int32_t>* a_13{};
    int32_t b_14{};
    ::BareRuby::Array<::BareRuby::Nilable<int32_t>>* c_15{};
    ::BareRuby::Array<bool>* d_16{};
    int32_t e_17{};
    ::BareRuby::Array<::BareRuby::Array<float>*>* f_18{};
    ::BareRuby::Array<::BareRuby::aot::Pin_1*>* g_19{};
    ::BareRuby::Array<uint8_t>* h_20{};
    ::BareRuby::Array<float>* arg_31{};
    ::BareRuby::Array<float>* arg_32{};
    ::BareRuby::ArrayRegion<int32_t, 3> region_21{};
    ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_22{};
    ::BareRuby::ArrayRegion<bool, 0> region_23{};
    ::BareRuby::ArrayRegion<::BareRuby::Array<float>*, 2> region_24{};
    ::BareRuby::ArrayRegion<float, 1> region_25{};
    ::BareRuby::ArrayRegion<float, 2> region_26{};
    ::BareRuby::ArrayRegion<::BareRuby::aot::Pin_1*, 2> region_27{};
    ::BareRuby::aot::Pin_1 region_28{};
    ::BareRuby::ArrayRegion<uint8_t, 2> region_29{};
    a_13 = region_21.assign({1, 2, 3});
    b_14 = ::BareRuby::aot::length_3(a_13);
    c_15 = region_22.assign({::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::Nilable<int32_t>{}});
    d_16 = region_23.assign({});
    ::BareRuby::ArrayRegion<bool, 2> region_30{};
    e_17 = ::BareRuby::aot::length_4(region_30.assign({false, false}));
    f_18 = (arg_31 = region_25.assign({1.5f}), arg_32 = region_26.assign({2.5f, 3.5f}), region_24.assign({arg_31, arg_32}));
    g_19 = region_27.assign({::BareRuby::aot::new_2(&region_28, 1), nullptr});
    h_20 = region_29.assign({static_cast<uint8_t>(true), 2});
  }
}
