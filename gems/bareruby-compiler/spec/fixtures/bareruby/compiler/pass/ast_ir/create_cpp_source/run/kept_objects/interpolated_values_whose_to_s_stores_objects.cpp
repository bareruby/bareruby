#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_39{"tag", 3};
const ::BareRuby::String string_49{" ", 1};
}

namespace BareRuby::aot {
struct Tag_1;
struct Link_2;
struct Object {};
struct Tag_1 {
  ::BareRuby::Nilable<int32_t> count{};
};
struct Link_2 : ::BareRuby::moving::Movable {
  ::BareRuby::Nilable<int32_t> value{};
  ::BareRuby::aot::Link_2* older{};
};
::BareRuby::aot::Link_2* links_11{};
void visit_references(Link_2& object) {
  ::BareRuby::moving::visit(object.older);
}
struct Storages_12 : ::BareRuby::moving::Movable {} storages_12{};
void visit_references(Storages_12&) {
  ::BareRuby::moving::visit(links_11);
}
::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1*, int32_t);
::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2*, ::BareRuby::Nilable<int32_t>, ::BareRuby::aot::Link_2*);
::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Link_2*);
::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2*);
::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2*, ::BareRuby::Nilable<int32_t>, ::BareRuby::aot::Link_2*);
int32_t initialize_8(::BareRuby::aot::Tag_1*, int32_t);
void add_9(::BareRuby::aot::Tag_1*, ::BareRuby::Nilable<int32_t>);
::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1*);
::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1* region_13, int32_t forwarded_14) {
  *region_13 = ::BareRuby::aot::Tag_1{};
  ::BareRuby::aot::initialize_8(region_13, forwarded_14);
  return region_13;
}
::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2* region_15, ::BareRuby::Nilable<int32_t> forwarded_16, ::BareRuby::aot::Link_2* forwarded_17) {
  ::BareRuby::Nilable<int32_t> arg_18{};
  ::BareRuby::aot::Link_2* arg_19{};
  arg_18 = forwarded_16;
  arg_19 = forwarded_17;
  *region_15 = ::BareRuby::aot::Link_2{};
  ::BareRuby::aot::initialize_7(region_15, arg_18, arg_19);
  return region_15;
}
::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Link_2* self_20) {
  return self_20->value;
}
::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2* self_21) {
  return self_21->older;
}
::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2* self_22, ::BareRuby::Nilable<int32_t> value_23, ::BareRuby::aot::Link_2* older_24) {
  self_22->value = value_23;
  return ((::BareRuby::moving::hold(self_22), self_22->older = older_24));
}
int32_t initialize_8(::BareRuby::aot::Tag_1* self_25, int32_t count_26) {
  return (self_25->count = ::BareRuby::Nilable<int32_t>{true, count_26}).value;
}
void add_9(::BareRuby::aot::Tag_1* self_27, ::BareRuby::Nilable<int32_t> count_28) {
  ::BareRuby::moving::Room region_31{};
  ::BareRuby::aot::Link_2 region_29{};
  ::BareRuby::Nilable<int32_t> arg_30{};
  ::BareRuby::Nilable<int32_t> arg_32{};
  ::BareRuby::aot::Link_2* arg_33{};
  ::BareRuby::Nilable<int32_t> arg_34{};
  ::BareRuby::moving::Frame frame_35{{&region_29}, {&region_31}};
  if ((arg_30 = count_28, (arg_30.present ? static_cast<void>(0) : std::terminate()), ::BareRuby::Integer::same(arg_30.value, 0))) {
    ::BareRuby::moving::leave({&region_29, region_31}, &::BareRuby::aot::storages_12);
    return;
  }
  links_11 = (arg_32 = count_28, arg_33 = links_11, ::BareRuby::aot::new_4(&region_29, arg_32, arg_33));
  ::BareRuby::aot::add_9(self_27, ::BareRuby::Nilable<int32_t>{true, (arg_34 = count_28, (arg_34.present ? static_cast<void>(0) : std::terminate()), ::BareRuby::Integer::minus(arg_34.value, 1))});
  if (region_31.small()) region_31.start = __builtin_alloca(region_31.grow());
  ::BareRuby::moving::receive(region_31);
  ::BareRuby::moving::leave({&region_29, region_31}, &::BareRuby::aot::storages_12);
  return;
}
::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1* self_36) {
  ::BareRuby::moving::Room region_38{};
  ::BareRuby::String* value_37{};
  ::BareRuby::moving::Frame frame_40{{}, {&region_38}};
  ::BareRuby::aot::add_9(self_36, self_36->count);
  if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
  ::BareRuby::moving::receive(region_38);
  value_37 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_39);
  ::BareRuby::moving::leave({region_38}, &::BareRuby::aot::storages_12);
  return value_37;
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Link_2>(); }
void detach_holders() { detach<::BareRuby::aot::Link_2>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_48{};
    ::BareRuby::moving::Room region_53{};
    ::BareRuby::aot::Object* self_41{&main_object};
    ::BareRuby::aot::Link_2* link_42{};
    ::BareRuby::String* arg_44{};
    ::BareRuby::aot::Tag_1* value_45{};
    ::BareRuby::aot::Tag_1 region_46{};
    ::BareRuby::String* text_47{};
    ::BareRuby::aot::Tag_1* value_50{};
    ::BareRuby::aot::Tag_1 region_51{};
    ::BareRuby::String* text_52{};
    std::array<const ::BareRuby::String*, 3> parts_54{};
    void* bytes_55{};
    ::BareRuby::Nilable<int32_t> arg_56{};
    ::BareRuby::String region_43{};
    ::BareRuby::aot::links_11 = nullptr;
    value_45 = ::BareRuby::aot::new_3(&region_46, 3);
    text_47 = ::BareRuby::aot::to_s_10(value_45);
    if (region_48.small()) region_48.start = __builtin_alloca(region_48.grow());
    ::BareRuby::moving::receive(region_48);
    value_50 = ::BareRuby::aot::new_3(&region_51, 2);
    text_52 = ::BareRuby::aot::to_s_10(value_50);
    if (region_53.small()) region_53.start = __builtin_alloca(region_53.grow());
    ::BareRuby::moving::receive(region_53);
    parts_54 = {text_47, &::BareRuby::aot::string_49, text_52};
    bytes_55 = __builtin_alloca(::BareRuby::joined_length(parts_54));
    region_43 = ::BareRuby::join(parts_54, bytes_55);
    arg_44 = &region_43;
    ::BareRuby::Object::show(arg_44);
    link_42 = ::BareRuby::aot::links_11;
    while (link_42 != nullptr) {
      (arg_56 = ::BareRuby::aot::value_5(link_42), (arg_56.present ? static_cast<void>(::BareRuby::Object::print(arg_56.value)) : std::terminate()));
      link_42 = ::BareRuby::aot::older_6(link_42);
    }
  }
}
