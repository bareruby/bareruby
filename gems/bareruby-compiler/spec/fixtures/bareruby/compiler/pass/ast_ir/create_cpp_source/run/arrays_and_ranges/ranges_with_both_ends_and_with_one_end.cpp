#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Range_1;
struct Range_2;
struct Range_3;
struct Range_4;
struct Object {};
struct Range_1 {
  int32_t begin{};
  float end{};
  bool exclude_end{};
};
struct Range_2 {
  int32_t begin{};
  bool exclude_end{};
};
struct Range_3 {
  int32_t end{};
  bool exclude_end{};
};
struct Range_4 {
  int32_t begin{};
  int32_t end{};
  bool exclude_end{};
};
int32_t begin_5(::BareRuby::aot::Range_1*);
int32_t begin_6(::BareRuby::aot::Range_2*);
float end_7(::BareRuby::aot::Range_1*);
int32_t end_8(::BareRuby::aot::Range_3*);
int32_t end_9(::BareRuby::aot::Range_4*);
void end_10(::BareRuby::aot::Range_2*);
bool exclude_end_p_11(::BareRuby::aot::Range_2*);
int32_t first_12(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*);
int32_t begin_5(::BareRuby::aot::Range_1* self_13) {
  return self_13->begin;
}
int32_t begin_6(::BareRuby::aot::Range_2* self_14) {
  return self_14->begin;
}
float end_7(::BareRuby::aot::Range_1* self_15) {
  return self_15->end;
}
int32_t end_8(::BareRuby::aot::Range_3* self_16) {
  return self_16->end;
}
int32_t end_9(::BareRuby::aot::Range_4* self_17) {
  return self_17->end;
}
void end_10(::BareRuby::aot::Range_2* self_18) {
}
bool exclude_end_p_11(::BareRuby::aot::Range_2* self_19) {
  return self_19->exclude_end;
}
int32_t first_12(::BareRuby::aot::Object* self_20, ::BareRuby::aot::Range_1* range_21) {
  return ::BareRuby::aot::begin_5(range_21);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_22{&main_object};
    ::BareRuby::aot::Range_1* a_23{};
    int32_t b_24{};
    float c_25{};
    ::BareRuby::aot::Range_2* d_26{};
    bool e_27{};
    int32_t f_28{};
    int32_t g_29{};
    ::BareRuby::aot::Range_4* h_30{};
    int32_t i_31{};
    int32_t j_32{};
    int32_t arg_38{};
    ::BareRuby::aot::Range_1 region_33{};
    ::BareRuby::aot::Range_2 region_34{};
    ::BareRuby::aot::Range_4 region_35{};
    a_23 = &(region_33 = ::BareRuby::aot::Range_1{1, 2.5f, false});
    b_24 = ::BareRuby::aot::first_12(self_22, a_23);
    c_25 = ::BareRuby::aot::end_7(a_23);
    d_26 = &(region_34 = ::BareRuby::aot::Range_2{3, true});
    e_27 = ::BareRuby::aot::exclude_end_p_11(d_26);
    ::BareRuby::aot::Range_2 region_36{};
    f_28 = ::BareRuby::aot::begin_6(&(region_36 = ::BareRuby::aot::Range_2{3, false}));
    ::BareRuby::aot::Range_3 region_37{};
    g_29 = ::BareRuby::aot::end_8(&(region_37 = ::BareRuby::aot::Range_3{4, false}));
    h_30 = ((i_31 = 5), arg_38 = i_31, &(region_35 = ::BareRuby::aot::Range_4{arg_38, 6, false}));
    j_32 = ::BareRuby::aot::end_9(h_30);
    ::BareRuby::aot::end_10(d_26);
  }
}
