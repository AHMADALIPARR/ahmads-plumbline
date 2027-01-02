// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
#include <TFile.h>
#include <TTree.h>
#include <TTreeReader.h>
#include <TTreeReaderArray.h>
#include <TTreeReaderValue.h>
#include <Math/Vector4D.h>
#include "RangeFile.hpp"
#include <algorithm>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <map>
#include <memory>
#include <set>
#include <stdexcept>
#include <string>
#include <tuple>
#include <utility>
#include <vector>

using Intervals=std::map<unsigned,std::vector<std::pair<unsigned,unsigned>>>;
static Intervals certification(const char* path){
    std::ifstream in(path); Intervals result; unsigned run,lo,hi;
    while(in>>run>>lo>>hi){if(lo>hi)throw std::runtime_error("invalid certified interval"); result[run].emplace_back(lo,hi);}
    if(!in.eof()||result.empty())throw std::runtime_error("unreadable certification");
    return result;
}
static bool good(const Intervals& c,unsigned run,unsigned lumi){
    auto it=c.find(run); if(it==c.end())return false;
    return std::any_of(it->second.begin(),it->second.end(),[&](auto r){return r.first<=lumi&&lumi<=r.second;});
}
static bool usable(float pt,float eta,float phi,float err,Int_t cut,bool veto){
    return std::isfinite(pt)&&std::isfinite(eta)&&std::isfinite(phi)&&std::isfinite(err)&&err>=0
        &&pt>=75&&std::fabs(eta)<2.5&&!(std::fabs(eta)>1.4442&&std::fabs(eta)<1.566)&&cut>=2&&veto;
}
int main(int argc,char**argv){
    try{
        if(argc!=7&&argc!=8)throw std::runtime_error("usage: nanoaod data|mc development|heldout URI CERT.tsv EVENTS.tsv SUMMARY.tsv [HTTPS_RANGE_FILE_SIZE]");
        std::string kind=argv[1],split=argv[2];
        if((kind!="data"&&kind!="mc")||(split!="development"&&split!="heldout"))throw std::runtime_error("dataset/split");
        const bool data=kind=="data";
        auto cert=certification(argv[4]);
        std::unique_ptr<TFile> file;
        if(argc==8)file=std::make_unique<RangeFile>(argv[3],std::stoll(argv[7]));
        else file.reset(TFile::Open(argv[3],"READ"));
        if(!file||file->IsZombie())throw std::runtime_error("native ROOT file open failed");
        auto* tree=file->Get<TTree>("Events");
        if(!tree)throw std::runtime_error("Events tree absent");
        for(const char* b: {"run","luminosityBlock","event","Photon_pt","Photon_eta","Photon_phi","Photon_energyErr","Photon_cutBased","Photon_electronVeto","HLT_DoublePhoton60"})
            if(!tree->GetBranch(b))throw std::runtime_error(std::string("missing required branch ")+b);
        if(!data&&!tree->GetBranch("genWeight"))throw std::runtime_error("missing MC generator weight");
        TTreeReader reader(tree);
        TTreeReaderValue<UInt_t> run(reader,"run"),lumi(reader,"luminosityBlock");
        TTreeReaderValue<ULong64_t> event(reader,"event");
        TTreeReaderArray<Float_t> pt(reader,"Photon_pt"),eta(reader,"Photon_eta"),phi(reader,"Photon_phi"),err(reader,"Photon_energyErr");
        TTreeReaderArray<Int_t> cut(reader,"Photon_cutBased");
        TTreeReaderArray<Bool_t> veto(reader,"Photon_electronVeto");
        TTreeReaderValue<Bool_t> trigger(reader,"HLT_DoublePhoton60");
        std::unique_ptr<TTreeReaderValue<Bool_t>> trigger85;
        std::unique_ptr<TTreeReaderArray<Float_t>> iso;
        if(tree->GetBranch("HLT_DoublePhoton85")) trigger85=std::make_unique<TTreeReaderValue<Bool_t>>(reader,"HLT_DoublePhoton85");
        if(tree->GetBranch("Photon_pfRelIso03_all")) iso=std::make_unique<TTreeReaderArray<Float_t>>(reader,"Photon_pfRelIso03_all");
        std::unique_ptr<TTreeReaderValue<Float_t>> weight;
        if(!data)weight=std::make_unique<TTreeReaderValue<Float_t>>(reader,"genWeight");
        std::ofstream out(argv[5]); if(!out)throw std::runtime_error("event output not writable");
        out<<"dataset\tsplit\tfile\tentry\trun\tlumi\tevent\tpt1_GeV\teta1\tphi1_rad\tenergyErr1_GeV\tpt2_GeV\teta2\tphi2_rad\tenergyErr2_GeV\tcut1\tcut2\tgenWeight\troot_mass_GeV\troot_pt_ratio\ttrigger85\tiso1\tiso2\n"<<std::fixed<<std::setprecision(12);
        long long scanned=0,certified=0,triggered=0,paired=0,selected=0;
        std::set<std::tuple<UInt_t,UInt_t,ULong64_t>> ids;
        const auto bound=std::min<Long64_t>(tree->GetEntries(),50000);
        if(bound<=0)throw std::runtime_error("empty Events tree");
        reader.SetEntriesRange(0,bound);
        while(reader.Next()){
            if(run.GetSetupStatus()<0||lumi.GetSetupStatus()<0||event.GetSetupStatus()<0||
               pt.GetSetupStatus()<0||eta.GetSetupStatus()<0||phi.GetSetupStatus()<0||err.GetSetupStatus()<0||
               cut.GetSetupStatus()<0||veto.GetSetupStatus()<0||trigger.GetSetupStatus()<0||
               (!data&&weight->GetSetupStatus()<0)||(trigger85&&trigger85->GetSetupStatus()<0)||
               (iso&&iso->GetSetupStatus()<0))throw std::runtime_error("ROOT reader type setup failed");
            ++scanned;
            if(!ids.emplace(*run,*lumi,*event).second)throw std::runtime_error("duplicate event in file");
            if(data&&!good(cert,*run,*lumi))continue;
            ++certified;
            if(!*trigger)continue;
            ++triggered;
            if(pt.GetSize()!=eta.GetSize()||pt.GetSize()!=phi.GetSize()||pt.GetSize()!=err.GetSize()||
               pt.GetSize()!=cut.GetSize()||pt.GetSize()!=veto.GetSize()||(iso&&pt.GetSize()!=iso->GetSize()))throw std::runtime_error("photon branch length mismatch");
            std::vector<std::size_t> idx;
            for(std::size_t i=0;i<pt.GetSize();++i)if(usable(pt[i],eta[i],phi[i],err[i],cut[i],veto[i]))idx.push_back(i);
            if(idx.size()<2)continue;
            std::stable_sort(idx.begin(),idx.end(),[&](auto a,auto b){return pt[a]>pt[b];});
            ++paired;
            auto a=idx[0],b=idx[1];
            ROOT::Math::PtEtaPhiMVector p1(pt[a],eta[a],phi[a],0),p2(pt[b],eta[b],phi[b],0);
            auto mass=(p1+p2).M();
            if(!std::isfinite(mass)||mass<150||mass>=500)continue;
            const double w=data?1.0:double(**weight);
            if(!std::isfinite(w)||w==0)throw std::runtime_error("invalid MC generator weight");
            ++selected;
            out<<(data?"CMS30554":"CMS34121")<<'\t'<<split<<'\t'<<argv[3]<<'\t'<<reader.GetCurrentEntry()<<'\t'
               <<*run<<'\t'<<*lumi<<'\t'<<*event<<'\t'<<pt[a]<<'\t'<<eta[a]<<'\t'<<phi[a]<<'\t'<<err[a]<<'\t'
               <<pt[b]<<'\t'<<eta[b]<<'\t'<<phi[b]<<'\t'<<err[b]<<'\t'<<cut[a]<<'\t'<<cut[b]<<'\t'<<w<<'\t'<<mass<<'\t'<<double(pt[b])/double(pt[a])<<'\t';
            if(trigger85)out<<(**trigger85?1:0);else out<<"NA";
            out<<'\t';
            if(iso)out<<(*iso)[a]<<'\t'<<(*iso)[b];else out<<"NA\tNA";
            out<<'\n';
        }
        if(scanned!=bound)throw std::runtime_error("incomplete bounded read");
        auto* range=dynamic_cast<RangeFile*>(file.get());
        if(range&&range->failed())throw std::runtime_error("incomplete HTTPS range read");
        if(!out)throw std::runtime_error("event output write failed");
        std::ofstream summary(argv[6]);
        summary<<"dataset\tsplit\tfile\ttree_entries\tscanned\tcertified_or_mc\ttriggered\tpaired\tselected\tfile_bytes_read\thttps_range_bytes\n"
               <<(data?"CMS30554":"CMS34121")<<'\t'<<split<<'\t'<<argv[3]<<'\t'<<tree->GetEntries()<<'\t'<<scanned<<'\t'
               <<certified<<'\t'<<triggered<<'\t'<<paired<<'\t'<<selected<<'\t'<<file->GetBytesRead()<<'\t'<<(range?range->transferred():0)<<'\n';
        if(!summary)throw std::runtime_error("summary output write failed");
        return 0;
    }catch(const std::exception&e){std::cerr<<e.what()<<'\n';return 1;}
}
