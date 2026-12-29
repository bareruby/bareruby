#include <cstdint>
#include "nilable.hpp"
#include "array.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> aref_1(::BareRuby::Array<int32_t>*, int32_t);
::BareRuby::Nilable<float> aref_2(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t);
uint8_t aref_3(::BareRuby::Array<bool>*, int32_t);
::BareRuby::Array<int32_t>* aref_4(::BareRuby::Array<::BareRuby::Array<int32_t>*>*, int32_t);
void aref_5(::BareRuby::Array<bool>*, int32_t);
void aref_6(::BareRuby::Array<bool>*, int32_t);
bool aref_7(::BareRuby::Array<bool>*, int32_t);
::BareRuby::Nilable<int32_t> aref_1(::BareRuby::Array<int32_t>* self_8, int32_t index_9) {
  int32_t* element_10{};
  return (element_10 = self_8->at(index_9), element_10 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_10} : ::BareRuby::Nilable<int32_t>{});
}
::BareRuby::Nilable<float> aref_2(::BareRuby::Array<::BareRuby::Nilable<float>>* self_11, int32_t index_12) {
  ::BareRuby::Nilable<float>* element_13{};
  return (element_13 = self_11->at(index_12), element_13 != nullptr ? *element_13 : ::BareRuby::Nilable<float>{});
}
uint8_t aref_3(::BareRuby::Array<bool>* self_14, int32_t index_15) {
  bool* element_16{};
  return (element_16 = self_14->at(index_15), element_16 != nullptr ? static_cast<uint8_t>(*element_16) : 2);
}
::BareRuby::Array<int32_t>* aref_4(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_17, int32_t index_18) {
  ::BareRuby::Array<int32_t>** element_19{};
  return (element_19 = self_17->at(index_18), element_19 != nullptr ? *element_19 : nullptr);
}
void aref_5(::BareRuby::Array<bool>* self_20, int32_t index_21) {
  static_cast<void>(self_20->at(index_21));
}
void aref_6(::BareRuby::Array<bool>* self_22, int32_t index_23) {
  static_cast<void>(self_22->at(index_23));
}
bool aref_7(::BareRuby::Array<bool>* self_24, int32_t index_25) {
  return self_24->at(index_25) != nullptr;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_26{&main_object};
    ::BareRuby::Array<int32_t>* a_27{};
    ::BareRuby::Nilable<int32_t> b_28{};
    ::BareRuby::Nilable<float> c_29{};
    uint8_t d_30{2};
    ::BareRuby::Array<int32_t>* e_31{};
    bool h_32{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_33{};
    ::BareRuby::ArrayRegion<::BareRuby::Array<int32_t>*, 2> region_34{};
    ::BareRuby::ArrayRegion<int32_t, 1> region_35{};
    ::BareRuby::ArrayRegion<bool, 1> region_36{};
    a_27 = region_33.assign({1, 2});
    b_28 = ::BareRuby::aot::aref_1(a_27, -1);
    ::BareRuby::ArrayRegion<::BareRuby::Nilable<float>, 2> region_37{};
    c_29 = ::BareRuby::aot::aref_2(region_37.assign({::BareRuby::Nilable<float>{true, 2.5f}, ::BareRuby::Nilable<float>{}}), 0);
    ::BareRuby::ArrayRegion<bool, 1> region_38{};
    d_30 = ::BareRuby::aot::aref_3(region_38.assign({true}), 5);
    e_31 = ::BareRuby::aot::aref_4(region_34.assign({region_35.assign({1}), nullptr}), 0);
    ::BareRuby::ArrayRegion<bool, 1> region_39{};
    ::BareRuby::aot::aref_5(region_39.assign({false}), 0);
    ::BareRuby::ArrayRegion<bool, 0> region_40{};
    ::BareRuby::aot::aref_6(region_40.assign({}), 0);
    h_32 = ::BareRuby::aot::aref_7(region_36.assign({false}), 0);
  }
}
