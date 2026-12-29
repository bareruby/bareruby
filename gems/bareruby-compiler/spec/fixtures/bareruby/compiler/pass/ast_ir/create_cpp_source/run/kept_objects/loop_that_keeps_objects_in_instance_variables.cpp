#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Sensor_1;
struct Reading_2;
struct Unit_3;
struct Object {};
struct Sensor_1 {
  ::BareRuby::aot::Reading_2* first{};
  ::BareRuby::aot::Reading_2* last{};
};
struct Reading_2 {
  ::BareRuby::aot::Unit_3* unit{};
};
struct Unit_3 {
  ::BareRuby::Nilable<int32_t> scale{};
};
void initialize_4(::BareRuby::aot::Sensor_1*);
::BareRuby::aot::Sensor_1* new_5(::BareRuby::aot::Sensor_1*);
::BareRuby::aot::Reading_2* new_6(::BareRuby::aot::Reading_2*, ::BareRuby::aot::Unit_3*, int32_t);
::BareRuby::aot::Unit_3* new_7(::BareRuby::aot::Unit_3*, int32_t);
::BareRuby::Nilable<int32_t> scale_8(::BareRuby::aot::Unit_3*);
int32_t initialize_9(::BareRuby::aot::Unit_3*, int32_t);
::BareRuby::aot::Unit_3* unit_10(::BareRuby::aot::Reading_2*);
::BareRuby::aot::Unit_3* initialize_11(::BareRuby::aot::Reading_2*, ::BareRuby::aot::Unit_3*, int32_t);
::BareRuby::aot::Reading_2* first_12(::BareRuby::aot::Sensor_1*);
::BareRuby::aot::Reading_2* last_13(::BareRuby::aot::Sensor_1*);
void poll_14(::BareRuby::aot::Sensor_1*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, int32_t);
void initialize_4(::BareRuby::aot::Sensor_1* self_15) {
}
::BareRuby::aot::Sensor_1* new_5(::BareRuby::aot::Sensor_1* region_16) {
  *region_16 = ::BareRuby::aot::Sensor_1{};
  ::BareRuby::aot::initialize_4(region_16);
  return region_16;
}
::BareRuby::aot::Reading_2* new_6(::BareRuby::aot::Reading_2* region_17, ::BareRuby::aot::Unit_3* region_18, int32_t forwarded_19) {
  *region_17 = ::BareRuby::aot::Reading_2{};
  ::BareRuby::aot::initialize_11(region_17, region_18, forwarded_19);
  return region_17;
}
::BareRuby::aot::Unit_3* new_7(::BareRuby::aot::Unit_3* region_20, int32_t forwarded_21) {
  *region_20 = ::BareRuby::aot::Unit_3{};
  ::BareRuby::aot::initialize_9(region_20, forwarded_21);
  return region_20;
}
::BareRuby::Nilable<int32_t> scale_8(::BareRuby::aot::Unit_3* self_22) {
  return self_22->scale;
}
int32_t initialize_9(::BareRuby::aot::Unit_3* self_23, int32_t scale_24) {
  return (self_23->scale = ::BareRuby::Nilable<int32_t>{true, scale_24}).value;
}
::BareRuby::aot::Unit_3* unit_10(::BareRuby::aot::Reading_2* self_25) {
  return self_25->unit;
}
::BareRuby::aot::Unit_3* initialize_11(::BareRuby::aot::Reading_2* self_26, ::BareRuby::aot::Unit_3* region_27, int32_t scale_28) {
  return (self_26->unit = ::BareRuby::aot::new_7(region_27, scale_28));
}
::BareRuby::aot::Reading_2* first_12(::BareRuby::aot::Sensor_1* self_29) {
  return self_29->first;
}
::BareRuby::aot::Reading_2* last_13(::BareRuby::aot::Sensor_1* self_30) {
  return self_30->last;
}
void poll_14(::BareRuby::aot::Sensor_1* self_31, ::BareRuby::aot::Reading_2* region_32, ::BareRuby::aot::Reading_2* region_33, ::BareRuby::aot::Reading_2* region_34, ::BareRuby::aot::Reading_2* region_35, ::BareRuby::aot::Reading_2* region_36, ::BareRuby::aot::Unit_3* region_37, ::BareRuby::aot::Unit_3* region_38, ::BareRuby::aot::Unit_3* region_39, ::BareRuby::aot::Unit_3* region_40, ::BareRuby::aot::Unit_3* region_41, int32_t count_42) {
  int32_t i_43{};
  ::BareRuby::aot::Reading_2* reading_44{};
  int32_t arg_45{};
  int32_t arg_46{};
  int32_t arg_47{};
  std::size_t choice_48{};
  i_43 = 0;
  while ((arg_45 = i_43, arg_46 = count_42, ::BareRuby::Integer::less(arg_45, arg_46))) {
    arg_47 = i_43;
    choice_48 = ::BareRuby::moving::unused({{region_32, region_37}, {region_33, region_38}, {region_34, region_39}, {region_35, region_40}, {region_36, region_41}}, {self_31->first, self_31->last, (self_31->first != nullptr ? self_31->first->unit : nullptr), (self_31->last != nullptr ? self_31->last->unit : nullptr)});
    reading_44 = ::BareRuby::aot::new_6(::BareRuby::moving::chosen({region_32, region_33, region_34, region_35, region_36}, choice_48), ::BareRuby::moving::chosen({region_37, region_38, region_39, region_40, region_41}, choice_48), arg_47);
    if (::BareRuby::Integer::less(i_43, 1)) {
      self_31->first = reading_44;
    }
    self_31->last = reading_44;
    i_43 = ::BareRuby::Integer::plus(i_43, 1);
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_49{&main_object};
    ::BareRuby::aot::Sensor_1* sensor_50{};
    ::BareRuby::aot::Reading_2* first_51{};
    ::BareRuby::aot::Reading_2* last_52{};
    ::BareRuby::aot::Unit_3* arg_64{};
    ::BareRuby::Nilable<int32_t> arg_65{};
    ::BareRuby::aot::Unit_3* arg_66{};
    ::BareRuby::Nilable<int32_t> arg_67{};
    ::BareRuby::aot::Sensor_1 region_53{};
    ::BareRuby::aot::Reading_2 region_54{};
    ::BareRuby::aot::Reading_2 region_55{};
    ::BareRuby::aot::Reading_2 region_56{};
    ::BareRuby::aot::Reading_2 region_57{};
    ::BareRuby::aot::Reading_2 region_58{};
    ::BareRuby::aot::Unit_3 region_59{};
    ::BareRuby::aot::Unit_3 region_60{};
    ::BareRuby::aot::Unit_3 region_61{};
    ::BareRuby::aot::Unit_3 region_62{};
    ::BareRuby::aot::Unit_3 region_63{};
    sensor_50 = ::BareRuby::aot::new_5(&region_53);
    ::BareRuby::aot::poll_14(sensor_50, &region_54, &region_55, &region_56, &region_57, &region_58, &region_59, &region_60, &region_61, &region_62, &region_63, 4);
    first_51 = ::BareRuby::aot::first_12(sensor_50);
    last_52 = ::BareRuby::aot::last_13(sensor_50);
    if (first_51 != nullptr) {
      (arg_65 = (arg_64 = ::BareRuby::aot::unit_10(first_51), (arg_64 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::scale_8(arg_64)), (arg_65.present ? static_cast<void>(::BareRuby::Object::show(arg_65.value)) : std::terminate()));
    }
    if (last_52 != nullptr) {
      (arg_67 = (arg_66 = ::BareRuby::aot::unit_10(last_52), (arg_66 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::scale_8(arg_66)), (arg_67.present ? static_cast<void>(::BareRuby::Object::show(arg_67.value)) : std::terminate()));
    }
  }
}
