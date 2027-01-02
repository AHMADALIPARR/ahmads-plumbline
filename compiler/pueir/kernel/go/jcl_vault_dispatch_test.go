// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"context"
	"fmt"
	"reflect"
	"testing"
)

type vaultDispatchCall struct {
	kind string
	job, step, source, destination uint32
	digest [32]byte
}

type vaultDispatchRecorder struct {
	calls []vaultDispatchCall
	receipts map[uint32]VaultCopyResult
	failSubmit, failAwait uint32
}

func (r *vaultDispatchRecorder) Submit(_ context.Context, job, step, source, destination uint32, digest [32]byte) error {
	r.calls = append(r.calls, vaultDispatchCall{"submit",job,step,source,destination,digest})
	if r.failSubmit == step { return fmt.Errorf("submit failure") }
	return nil
}

func (r *vaultDispatchRecorder) Await(_ context.Context, job, step uint32) (VaultCopyResult,error) {
	r.calls = append(r.calls, vaultDispatchCall{kind:"await",job:job,step:step})
	if r.failAwait == step { return VaultCopyResult{},fmt.Errorf("await failure") }
	return r.receipts[step],nil
}

func TestVaultOpcodeDispatch(t *testing.T) {
	c,b := gateJobFixture(t),vaultFixture()
	m,err := ProjectVaultJobs(c,8,9,b)
	if err != nil { t.Fatal(err) }
	frame,digest,err := EncodeVaultJobFrame(c,m,b)
	if err != nil { t.Fatal(err) }
	report := VaultCopyResult{Status:VaultSucceeded,NewDestination:true,Digest:b.ReportDigest}
	manifest := VaultCopyResult{Status:VaultSucceeded,NewDestination:true,Digest:b.ManifestDigest}
	reportCalls := []vaultDispatchCall{
		{"submit",9,1,b.ReportSource,b.ReportDestination,b.ReportDigest},
		{kind:"await",job:9,step:1},
	}
	allCalls := append(append([]vaultDispatchCall{},reportCalls...),
		vaultDispatchCall{"submit",9,4,b.ManifestSource,b.ManifestDestination,b.ManifestDigest},
		vaultDispatchCall{kind:"await",job:9,step:4})
	wrong := report; wrong.Digest = b.ManifestDigest
	overwrite := report; overwrite.NewDestination = false
	nonzero := report; nonzero.ExitCode = 4
	badManifest := manifest; badManifest.Digest = b.ReportDigest
	for _,tc := range []struct{
		name string
		r,m VaultCopyResult
		want VaultNext
		calls []vaultDispatchCall
		trace []uint32
		wantErr bool
	}{
		{"complete",report,manifest,VaultLocalCopiesComplete,allCalls,[]uint32{1,2,3,4,5},false},
		{"report-failed",VaultCopyResult{Status:VaultFailed},manifest,VaultSkipManifest,reportCalls,[]uint32{1,2,3},false},
		{"report-timeout",VaultCopyResult{Status:VaultTimeout},manifest,VaultSkipManifest,reportCalls,[]uint32{1,2,3},false},
		{"report-blocked",VaultCopyResult{Status:VaultBlocked},manifest,VaultSkipManifest,reportCalls,[]uint32{1,2,3},false},
		{"wrong-digest",wrong,manifest,VaultSkipManifest,reportCalls,[]uint32{1,2,3},false},
		{"overwrite",overwrite,manifest,VaultSkipManifest,reportCalls,[]uint32{1,2,3},false},
		{"nonzero-exit",nonzero,manifest,VaultSkipManifest,reportCalls,[]uint32{1,2,3},false},
		{"pending",VaultCopyResult{Status:VaultRunning},manifest,VaultReject,reportCalls,[]uint32{1,2},true},
		{"unknown",VaultCopyResult{Status:99},manifest,VaultReject,reportCalls,[]uint32{1,2},true},
		{"manifest-failed",report,VaultCopyResult{Status:VaultFailed},VaultManifestFailed,allCalls,[]uint32{1,2,3,4,5},false},
		{"manifest-digest",report,badManifest,VaultManifestFailed,allCalls,[]uint32{1,2,3,4,5},false},
		{"manifest-pending",report,VaultCopyResult{Status:VaultRunning},VaultReject,allCalls,[]uint32{1,2,3,4,5},true},
	}{
		t.Run(tc.name,func(t *testing.T){
			bk:=&vaultDispatchRecorder{receipts:map[uint32]VaultCopyResult{1:tc.r,4:tc.m}}
			out,e:=DispatchVaultOpcodes(context.Background(),frame,b,digest,bk)
			if (e!=nil)!=tc.wantErr || out.Next!=tc.want || !reflect.DeepEqual(bk.calls,tc.calls) || !reflect.DeepEqual(out.Attempted,tc.trace){
				t.Fatalf("out=%+v err=%v calls=%+v",out,e,bk.calls)
			}
		})
	}
	for _,tc:=range []struct{submit,await uint32; count int}{{1,0,1},{0,1,2},{4,0,3},{0,4,4}}{
		bk:=&vaultDispatchRecorder{receipts:map[uint32]VaultCopyResult{1:report,4:manifest},failSubmit:tc.submit,failAwait:tc.await}
		out,e:=DispatchVaultOpcodes(context.Background(),frame,b,digest,bk)
		if e==nil || out.Next!=VaultReject || len(bk.calls)!=tc.count { t.Fatalf("backend failure %+v %v",out,e) }
	}
	bk:=&vaultDispatchRecorder{}
	tampered:=append([]byte(nil),frame...); tampered[len(tampered)-1]^=1
	if _,e:=DispatchVaultOpcodes(context.Background(),tampered,b,digest,bk);e==nil || len(bk.calls)!=0 { t.Fatal("tamper reached backend") }
	if _,e:=DispatchVaultOpcodes(context.Background(),frame,b,gateJobDigest(frame),bk);e==nil || len(bk.calls)!=0 { t.Fatal("wrong domain reached backend") }
	ctx,cancel:=context.WithCancel(context.Background());cancel()
	if _,e:=DispatchVaultOpcodes(ctx,frame,b,digest,bk);e==nil || len(bk.calls)!=0 { t.Fatal("cancel reached backend") }
}
