// SPDX-License-Identifier: MPL-2.0
// Structural wire codec for WolframSemantics.v. No evaluation of input.
package main

import (
 "fmt"
 "io"
 "math/big"
 "os"
 "strconv"
 "strings"
 "unicode/utf8"
)

const maxBytes = 65536
const maxDepth = 64
const maxNodes = 4096
const maxDigits = 1024

// Q is kept as its original numerator and positive denominator, NOT Qred.
// For an application, children[0] is the head; the rest are arguments.
type expr struct { tag, a, b string; children []*expr }
type pat struct { tag, name, head string; literal *expr }
type parser struct { s string; i, nodes int }
func fail() { panic("invalid or out-of-bound S-expression") }
func (p *parser) ws() { for p.i<len(p.s) && strings.ContainsRune(" \t\r\n",rune(p.s[p.i])) { p.i++ } }
func (p *parser) take(c byte) { p.ws(); if p.i==len(p.s)||p.s[p.i]!=c { fail() }; p.i++ }
func (p *parser) end() bool { p.ws(); return p.i<len(p.s)&&p.s[p.i]==')' }
func (p *parser) atom() string {
 p.ws(); start:=p.i
 for p.i<len(p.s) && !strings.ContainsRune("()\" \t\r\n",rune(p.s[p.i])) { p.i++ }
 if start==p.i { fail() }; return p.s[start:p.i]
}
func (p *parser) quoted() string {
 p.ws(); start:=p.i; p.take('"')
 for p.i<len(p.s) {
  c:=p.s[p.i]; p.i++
  if c=='\\' { if p.i==len(p.s) { fail() }; p.i++; continue }
  if c=='"' { v,e:=strconv.Unquote(p.s[start:p.i]); if e!=nil { fail() }; return v }
 }
 fail(); return ""
}
func integer(s string, positive bool) string {
 if len(s)>maxDigits+1 { fail() }; n,ok:=new(big.Int).SetString(s,10)
 if !ok || n.String()!=s || (positive&&n.Sign()<=0) { fail() }; return s
}
func (p *parser) expression(d int) *expr {
 p.nodes++; if d>maxDepth||p.nodes>maxNodes { fail() }
 p.take('('); e:=&expr{tag:p.atom()}
 switch e.tag {
 case "num": e.a=integer(p.atom(),false); e.b=integer(p.atom(),true)
 case "str","sym": e.a=p.quoted()
 case "list","app":
  for !p.end() { e.children=append(e.children,p.expression(d+1)) }
  if e.tag=="app"&&len(e.children)==0 { fail() }
 default: fail()
 }
 p.take(')'); return e
}
func (p *parser) pattern() *pat {
 p.take('('); v:=&pat{tag:p.atom()}
 switch v.tag { case "blank": v.name=p.quoted(); case "blankh": v.name=p.quoted(); v.head=p.quoted(); case "lit": v.literal=p.expression(1); default: fail() }
 p.take(')'); return v
}
func parse(s string, pattern bool) (v any, err error) {
 defer func(){ if r:=recover(); r!=nil { v=nil; err=fmt.Errorf("%v",r) } }()
 if len(s)>maxBytes || !utf8.ValidString(s) { fail() }
 p:=parser{s:s}; if pattern { v=p.pattern() } else { v=p.expression(1) }; p.ws(); if p.i!=len(s) { fail() }; return
}
func (e *expr) String() string {
 switch e.tag {
 case "num": return "(num "+e.a+" "+e.b+")"
 case "str","sym": return "("+e.tag+" "+strconv.Quote(e.a)+")"
 default: var b strings.Builder; b.WriteString("("+e.tag); for _,c:=range e.children { b.WriteByte(' '); b.WriteString(c.String()) }; b.WriteByte(')'); return b.String()
 }
}
func (p *pat) String() string {
 switch p.tag { case "blank": return "(blank "+strconv.Quote(p.name)+")"; case "blankh": return "(blankh "+strconv.Quote(p.name)+" "+strconv.Quote(p.head)+")"; default: return "(lit "+p.literal.String()+")" }
}
// Qeq_bool compares rational values; head_name checks the raw denominator.
func rat(e *expr) *big.Rat { r,ok:=new(big.Rat).SetString(e.a+"/"+e.b); if !ok { fail() }; return r }
func equal(a,b *expr) bool {
 if a.tag!=b.tag { return false }; if a.tag=="num" { return rat(a).Cmp(rat(b))==0 }
 if a.a!=b.a||a.b!=b.b||len(a.children)!=len(b.children) { return false }
 for i:=range a.children { if !equal(a.children[i],b.children[i]) { return false } }; return true
}
func head(e *expr) string {
 switch e.tag { case "num": if e.b=="1" { return "Integer" }; return "Rational"; case "str": return "String"; case "sym": return "Symbol"; case "list": return "List"; case "app": if e.children[0].tag=="sym" { return e.children[0].a }; return "Expression" }; fail(); return ""
}
// Match uses first binding, as in lookup/bind_one. Substitution is simultaneous.
type binding struct { name string; value *expr }
func lookup(b []binding,n string) *expr { for _,x:=range b { if x.name==n { return x.value } }; return nil }
func match(ps []*pat,vs []*expr) ([]binding,bool) {
 if len(ps)!=len(vs) { return nil,false }; var b []binding
 for i,p:=range ps { v:=vs[i]; if p.tag=="lit" { if !equal(p.literal,v) { return nil,false }; continue }; if p.tag=="blankh"&&head(v)!=p.head { return nil,false }; if x:=lookup(b,p.name); x!=nil { if !equal(x,v) { return nil,false } } else { b=append([]binding{{p.name,v}},b...) } }; return b,true
}
func subst(b []binding,e *expr) *expr {
 if e.tag=="sym" { if v:=lookup(b,e.a); v!=nil { return v } }; r:=&expr{tag:e.tag,a:e.a,b:e.b}; for _,c:=range e.children { r.children=append(r.children,subst(b,c)) }; return r
}
type downvalue struct { name string; patterns []*pat; body *expr }
func apply(ds []downvalue,name string,vs []*expr) *expr { for _,d:=range ds { if d.name==name { if b,ok:=match(d.patterns,vs); ok { return subst(b,d.body) } } }; return nil }
func main() {
 if len(os.Args)!=2 || (os.Args[1]!="expr"&&os.Args[1]!="pat") { fmt.Fprintln(os.Stderr,"usage: bridge expr|pat < input"); os.Exit(2) }
 b,e:=io.ReadAll(io.LimitReader(os.Stdin,maxBytes+1)); if e!=nil { fmt.Fprintln(os.Stderr,e); os.Exit(2) }; v,e:=parse(string(b),os.Args[1]=="pat"); if e!=nil { fmt.Fprintln(os.Stderr,e); os.Exit(2) }; fmt.Println(v)
}
