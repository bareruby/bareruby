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
  int64_t arg_9{};
  int32_t arg_10{};
  int32_t* element_11{};
  return (arg_9 = index_7, arg_10 = value_8, element_11 = self_6->at(arg_9), (element_11 != nullptr ? static_cast<void>(0) : std::terminate()), *element_11 = arg_10, arg_10);
}
void aset_2(::BareRuby::Array<::BareRuby::Nilable<float>>* self_12, int32_t index_13) {
  int32_t arg_14{};
  ::BareRuby::Nilable<float>* element_15{};
  (arg_14 = index_13, element_15 = self_12->at(arg_14), (element_15 != nullptr ? static_cast<void>(0) : std::terminate()), *element_15 = ::BareRuby::Nilable<float>{}, static_cast<void>(0));
}
float aset_3(::BareRuby::Array<::BareRuby::Nilable<float>>* self_16, int32_t index_17, float value_18) {
  int32_t arg_19{};
  float arg_20{};
  ::BareRuby::Nilable<float>* element_21{};
  return (arg_19 = index_17, arg_20 = value_18, element_21 = self_16->at(arg_19), (element_21 != nullptr ? static_cast<void>(0) : std::terminate()), *element_21 = ::BareRuby::Nilable<float>{true, arg_20}, arg_20);
}
void aset_4(::BareRuby::Array<bool>* self_22, int32_t index_23) {
  int32_t arg_24{};
  bool* element_25{};
  (arg_24 = index_23, element_25 = self_22->at(arg_24), (element_25 != nullptr ? static_cast<void>(0) : std::terminate()), *element_25 = false, static_cast<void>(0));
}
::BareRuby::Array<int32_t>* aset_5(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_26, int32_t index_27, ::BareRuby::Array<int32_t>* value_28) {
  int32_t arg_29{};
  ::BareRuby::Array<int32_t>* arg_30{};
  ::BareRuby::Array<int32_t>** element_31{};
  return (arg_29 = index_27, arg_30 = value_28, element_31 = self_26->at(arg_29), (element_31 != nullptr ? static_cast<void>(0) : std::terminate()), *element_31 = arg_30, arg_30);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_32{&main_object};
    ::BareRuby::Array<int32_t>* a_33{};
    int32_t b_34{};
    ::BareRuby::Array<::BareRuby::Nilable<float>>* c_35{};
    ::BareRuby::Array<bool>* d_36{};
    ::BareRuby::Array<::BareRuby::Array<int32_t>*>* e_37{};
    ::BareRuby::Array<::BareRuby::Array<int32_t>*>* arg_42{};
    ::BareRuby::Array<int32_t>* arg_43{};
    ::BareRuby::ArrayRegion<int32_t, 2> region_38{};
    ::BareRuby::ArrayRegion<::BareRuby::Nilable<float>, 2> region_39{};
    ::BareRuby::ArrayRegion<bool, 1> region_40{};
    ::BareRuby::ArrayRegion<::BareRuby::Array<int32_t>*, 2> region_41{};
    a_33 = region_38.assign({1, 2});
    ::BareRuby::aot::aset_1(a_33, static_cast<int64_t>(-1), 5);
    b_34 = (::BareRuby::aot::aset_1(a_33, 3000000000, 6), 6);
    c_35 = region_39.assign({::BareRuby::Nilable<float>{true, 2.5f}, ::BareRuby::Nilable<float>{}});
    ::BareRuby::aot::aset_2(c_35, 0);
    ::BareRuby::aot::aset_3(c_35, 1, 3.5f);
    d_36 = region_40.assign({false});
    ::BareRuby::aot::aset_4(d_36, 0);
    e_37 = region_41.assign({a_33, nullptr});
    (arg_42 = e_37, arg_43 = a_33, ::BareRuby::aot::aset_5(arg_42, 1, arg_43));
  }
}
