package main
import ("testing";"fmt";"strings")
func E(s string)*expr { v,e:=parse(s,false); if e!=nil { panic(e) }; return v.(*expr) }
func P(s string)*pat { v,e:=parse(s,true); if e!=nil { panic(e) }; return v.(*pat) }
func TestCodec(t *testing.T) {
 base:=[]string{`(num 0 1)`,`(num -3 7)`,`(num 2 2)`,`(str "")`,`(str "hello world ( ) \" \\ \x00 \xff")`,`(sym "")`,`(sym "List")`,`(list)`,`(app (sym "f"))`}
 corpus:=append([]string{},base...)
 for _,a:=range base { for _,b:=range base { corpus=append(corpus,"(list "+a+" "+b+")","(app "+a+" "+b+")","(app (app "+a+") "+b+")") } }
 for _,s:=range corpus { v:=E(s); if v.String()!=s || E(v.String()).String()!=s { t.Fatal(s,v) } }
 for _,s:=range []string{`(blank "x")`,`(blankh "x" "Integer")`,`(lit (num 2 2))`,`(lit (app (sym "f")))`} { if P(s).String()!=s { t.Fatal(s) } }
 t.Logf("%d expression roundtrips + 4 pattern roundtrips",len(corpus))
}
func TestReject(t *testing.T) {
 bad:=[]string{"",`(num 1 0)`,`(num 1 -2)`,`(num 01 2)`,`(num +1 2)`,`(num -0 2)`,`(num 1 1 2)`,`(sym x)`,`(str "\q")`,`(app)`,`(list`,`(foo)`,`(list) (list)`,`(list (blank "x"))`,strings.Repeat("(list ",65)+strings.Repeat(")",65),"(list "+strings.Repeat("(list) ",4096)+")",strings.Repeat(" ",maxBytes+1),"(num "+strings.Repeat("9",1026)+" 1)"}
 for _,s:=range bad { if _,e:=parse(s,false);e==nil { t.Fatal("accepted",s[:min(len(s),80)]) } }
 for _,s:=range []string{`(blank)`,`(blankh "x")`,`(lit (app))`,`(sym "x")`} { if _,e:=parse(s,true);e==nil { t.Fatal(s) } }
 t.Logf("%d rejected cases",len(bad)+4)
}
func TestSemantics(t *testing.T) {
 a,b:=E(`(num 1 1)`),E(`(num 2 2)`); if !equal(a,b)||head(a)!="Integer"||head(b)!="Rational" { t.Fatal("Q semantics") }
 if equal(E(`(list)`),E(`(app (sym "List"))`)) { t.Fatal("constructor collision") }
 if head(E(`(app (num 1 1))`))!="Expression" { t.Fatal("non-symbol head") }
 p:=P(`(blank "x")`); h:=P(`(blankh "x" "Integer")`); l:=P(`(lit (num 3 3))`)
 if _,ok:=match([]*pat{p,p},[]*expr{a,b});!ok { t.Fatal("repeat") }; if _,ok:=match([]*pat{p,p},[]*expr{a,E(`(num 2 1)`)});ok { t.Fatal("repeat mismatch") }
 if _,ok:=match([]*pat{h},[]*expr{b});ok { t.Fatal("raw head") }; if _,ok:=match([]*pat{l},[]*expr{a});!ok { t.Fatal("literal") }
 ds:=[]downvalue{{"other",[]*pat{p},E(`(sym "bad")`)},{"f",[]*pat{h},E(`(sym "x")`)},{"f",[]*pat{p},E(`(app (sym "x") (list (sym "x")))`)}}
 if apply(ds,"f",[]*expr{a}).String()!=a.String() { t.Fatal("first") }; if got:=apply(ds,"f",[]*expr{b}).String();got!=fmt.Sprintf("(app %s (list %s))",b,b) { t.Fatal(got) }
 if apply(ds,"f",nil)!=nil || apply(ds,"missing",[]*expr{a})!=nil { t.Fatal("arity or missing") }
 if got:=subst([]binding{{"x",E(`(sym "y")`)},{"y",a}},E(`(sym "x")`)).String();got!=`(sym "y")` { t.Fatal("recursive substitution",got) }
}
