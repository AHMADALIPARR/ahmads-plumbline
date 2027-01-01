// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Optional measurement-only GDExtension using Godot's generated official ABI.
// No Godot-side computation, no authority operation, no alternate router.
#include "gdextension_interface.h"
#include "kernel.hpp"
#include <cstdint>
#include <cstddef>
#include <cstdio>

namespace {
GDExtensionInterfaceStringNameNewWithUtf8Chars make_name;
GDExtensionInterfaceStringNewWithUtf8Chars make_string;
GDExtensionInterfaceVariantGetPtrDestructor get_destructor;
GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
GDExtensionInterfaceVariantGetType get_type;
GDExtensionInterfaceVariantDestroy destroy_variant;
GDExtensionVariantFromTypeConstructorFunc int_variant;
GDExtensionTypeFromVariantConstructorFunc from_int_variant;
GDExtensionClassLibraryPtr library_handle;
class Name {
    alignas(std::max_align_t) unsigned char bytes[8]{};
public:
    explicit Name(const char *str){make_name(bytes,str);}
    ~Name(){get_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME)(bytes);}
    void *ptr(){return bytes;}
    Name(const Name&)=delete;Name&operator=(const Name&)=delete;
};
class Text {
    alignas(std::max_align_t) unsigned char bytes[8]{};
public:
    explicit Text(const char *str){make_string(bytes,str);}
    ~Text(){get_destructor(GDEXTENSION_VARIANT_TYPE_STRING)(bytes);}
    void *ptr(){return bytes;}
    Text(const Text&)=delete;Text&operator=(const Text&)=delete;
};
struct Method {const char *name;unsigned args;};
Method mul={"gf_mul",2},batch={"gf_batch_checksum",1};
std::int64_t invoke(const Method *m,std::int64_t x,std::int64_t y){
    return m==&mul?dream::gf_mul(x,y):dream::gf_batch_checksum(x);
}
void variant_call(void *data,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr *args,GDExtensionInt count,GDExtensionVariantPtr ret,GDExtensionCallError *error){
    const auto *m=static_cast<Method*>(data);
    std::int64_t values[2]={0,0};std::int64_t result=-1;
    error->error=GDEXTENSION_CALL_OK;error->argument=0;error->expected=0;
    if(count!=m->args){error->error=count<m->args?GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS:GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;error->expected=static_cast<int32_t>(m->args);}
    else {
        for(unsigned k=0;k<m->args;++k){
            if(get_type(args[k])!=GDEXTENSION_VARIANT_TYPE_INT){error->error=GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;error->argument=static_cast<int32_t>(k);error->expected=GDEXTENSION_VARIANT_TYPE_INT;break;}
            from_int_variant(&values[k],const_cast<GDExtensionVariantPtr>(args[k]));
        }
        if(error->error==GDEXTENSION_CALL_OK)result=invoke(m,values[0],values[1]);
    }
    destroy_variant(ret);int_variant(ret,&result);
}
void ptr_call(void *data,GDExtensionClassInstancePtr,const GDExtensionConstTypePtr *args,GDExtensionTypePtr ret){
    const auto *m=static_cast<Method*>(data);
    const auto x=*static_cast<const std::int64_t*>(args[0]);
    const auto y=m->args==2?*static_cast<const std::int64_t*>(args[1]):0;
    *static_cast<std::int64_t*>(ret)=invoke(m,x,y);
}
void free_instance(void *,GDExtensionClassInstancePtr){}
void add_method(Name &class_name,Method &m) {
    Name method(m.name),empty(""),a("a"),b("b");Text hint("");
    GDExtensionPropertyInfo result{GDEXTENSION_VARIANT_TYPE_INT,empty.ptr(),empty.ptr(),0,hint.ptr(),6};
    GDExtensionPropertyInfo args[2]={{GDEXTENSION_VARIANT_TYPE_INT,a.ptr(),empty.ptr(),0,hint.ptr(),6},{GDEXTENSION_VARIANT_TYPE_INT,b.ptr(),empty.ptr(),0,hint.ptr(),6}};
    GDExtensionClassMethodArgumentMetadata meta[2]={GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64,GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64};
    GDExtensionClassMethodInfo info{};
    info.name=method.ptr();info.method_userdata=&m;info.call_func=variant_call;info.ptrcall_func=ptr_call;
    info.method_flags=GDEXTENSION_METHOD_FLAG_STATIC|GDEXTENSION_METHOD_FLAG_NORMAL;
    info.has_return_value=1;info.return_value_info=&result;info.return_value_metadata=GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
    info.argument_count=m.args;info.arguments_info=args;info.arguments_metadata=meta;
    register_method(library_handle,class_name.ptr(),&info);
}
void initialize(void *,GDExtensionInitializationLevel level){
    if(level!=GDEXTENSION_INITIALIZATION_SCENE)return;
    Name cls("DreamPlanetBench"),parent("Object");
    GDExtensionClassCreationInfo6 info{};
    info.is_abstract=1;info.is_exposed=1;info.free_instance_func=free_instance;
    register_class(library_handle,cls.ptr(),parent.ptr(),&info);
    add_method(cls,mul);add_method(cls,batch);
}
void deinitialize(void *,GDExtensionInitializationLevel level){
    if(level==GDEXTENSION_INITIALIZATION_SCENE){Name cls("DreamPlanetBench");unregister_class(library_handle,cls.ptr());}
}
}
extern "C" __attribute__((visibility("default"))) GDExtensionBool dreamplanet_init(GDExtensionInterfaceGetProcAddress get,GDExtensionClassLibraryPtr lib,GDExtensionInitialization *init){
    static_assert(sizeof(void*)==8,"qualified 64-bit ABI only");
    library_handle=lib;
#define LOAD(member,type,symbol) member=reinterpret_cast<type>(get(symbol));if(!member)return 0
    LOAD(make_name,GDExtensionInterfaceStringNameNewWithUtf8Chars,"string_name_new_with_utf8_chars");
    LOAD(make_string,GDExtensionInterfaceStringNewWithUtf8Chars,"string_new_with_utf8_chars");
    LOAD(get_destructor,GDExtensionInterfaceVariantGetPtrDestructor,"variant_get_ptr_destructor");
    LOAD(register_class,GDExtensionInterfaceClassdbRegisterExtensionClass6,"classdb_register_extension_class6");
    LOAD(register_method,GDExtensionInterfaceClassdbRegisterExtensionClassMethod,"classdb_register_extension_class_method");
    LOAD(unregister_class,GDExtensionInterfaceClassdbUnregisterExtensionClass,"classdb_unregister_extension_class");
    LOAD(get_type,GDExtensionInterfaceVariantGetType,"variant_get_type");
    LOAD(destroy_variant,GDExtensionInterfaceVariantDestroy,"variant_destroy");
    auto get_from=reinterpret_cast<GDExtensionInterfaceGetVariantFromTypeConstructor>(get("get_variant_from_type_constructor"));
    auto get_to=reinterpret_cast<GDExtensionInterfaceGetVariantToTypeConstructor>(get("get_variant_to_type_constructor"));
    if(!get_from||!get_to)return 0;
    int_variant=get_from(GDEXTENSION_VARIANT_TYPE_INT);from_int_variant=get_to(GDEXTENSION_VARIANT_TYPE_INT);
#undef LOAD
    if(!int_variant||!from_int_variant)return 0;
    init->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE;init->userdata=nullptr;init->initialize=initialize;init->deinitialize=deinitialize;return 1;
}
