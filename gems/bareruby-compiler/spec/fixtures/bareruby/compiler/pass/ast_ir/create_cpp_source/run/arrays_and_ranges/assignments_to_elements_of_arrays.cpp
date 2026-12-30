#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "array.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t aset_1(::BareRuby::Array<int32_t>*, int64_t, int32_t);
void aset_2(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t);
float aset_3(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t, float);
void aset_4(::BareRuby::Array<bool>*, int32_t);
::BareRuby::Array<int32_t>* aset_5(::BareRuby::Array<::BareRuby::Array<int32_t>*>*, int32_t, ::BareRuby::Array<int32_t>*);
int32_t aset_1(::BareRuby::Array<int32_t>* self_6, int64_t index_7, int32_t value_8) {
  int32_t* element_9{};
  return (element_9 = self_6->at(index_7), (element_9 != nullptr ? static_cast<void>(0) : std::terminate()), *element_9 = value_8, value_8);
}
void aset_2(::BareRuby::Array<::BareRuby::Nilable<float>>* self_10, int32_t index_11) {
  ::BareRuby::Nilable<float>* element_12{};
  (element_12 = self_10->at(index_11), (element_12 != nullptr ? static_cast<void>(0) : std::terminate()), *element_12 = ::BareRuby::Nilable<float>{}, static_cast<void>(0));
}
float aset_3(::BareRuby::Array<::BareRuby::Nilable<float>>* self_13, int32_t index_14, float value_15) {
  ::BareRuby::Nilable<float>* element_16{};
  return (element_16 = self_13->at(index_14), (element_16 != nullptr ? static_cast<void>(0) : std::terminate()), *element_16 = ::BareRuby::Nilable<float>{true, value_15}, value_15);
}
void aset_4(::BareRuby::Array<bool>* self_17, int32_t index_18) {
  bool* element_19{};
  (element_19 = self_17->at(index_18), (element_19 != nullptr ? static_cast<void>(0) : std::terminate()), *element_19 = false, static_cast<void>(0));
}
::BareRuby::Array<int32_t>* aset_5(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_20, int32_t index_21, ::BareRuby::Array<int32_t>* value_22) {
  ::BareRuby::Array<int32_t>** element_23{};
  return (element_23 = self_20->at(index_21), (element_23 != nullptr ? static_cast<void>(0) : std::terminate()), *element_23 = value_22, value_22);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_24{&main_object};
    ::BareRuby::Array<int32_t>* a_25{};
    int32_t b_26{};
    ::BareRuby::Array<::BareRuby::Nilable<float>>* c_27{};
    ::BareRuby::Array<bool>* d_28{};
    ::BareRuby::Array<::BareRuby::Array<int32_t>*>* e_29{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_30{};
    ::BareRuby::ArrayRegion<::BareRuby::Nilable<float>, 2> region_31{};
    ::BareRuby::ArrayRegion<bool, 1> region_32{};
    ::BareRuby::ArrayRegion<::BareRuby::Array<int32_t>*, 2> region_33{};
    a_25 = region_30.assign({1, 2});
    ::BareRuby::aot::aset_1(a_25, static_cast<int64_t>(-1), 5);
    b_26 = (::BareRuby::aot::aset_1(a_25, 3000000000, 6), 6);
    c_27 = region_31.assign({::BareRuby::Nilable<float>{true, 2.5f}, ::BareRuby::Nilable<float>{}});
    ::BareRuby::aot::aset_2(c_27, 0);
    ::BareRuby::aot::aset_3(c_27, 1, 3.5f);
    d_28 = region_32.assign({false});
    ::BareRuby::aot::aset_4(d_28, 0);
    e_29 = region_33.assign({a_25, nullptr});
    ::BareRuby::aot::aset_5(e_29, 1, a_25);
  }
}
