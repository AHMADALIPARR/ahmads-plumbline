// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
#ifndef PHOTON_RANGE_FILE_HPP
#define PHOTON_RANGE_FILE_HPP
#include <TFile.h>
#include <curl/curl.h>
#include <algorithm>
#include <cerrno>
#include <cstring>
#include <cctype>
#include <cstdio>
#include <utility>
#include <iostream>
#include <map>
#include <memory>
#include <string>
#include <vector>

// ROOT owns the file format and decompression; libcurl supplies read-only,
// checked HTTPS byte ranges through the host's configured HTTP transport.
class RangeFile final : public TFile {
    static constexpr Long64_t block=1LL<<20, byteBudget=128LL<<20;
    const std::string url_;
    const Long64_t size_;
    Long64_t cursor_=0, begin_=-1, fetched_=0;
    std::vector<char> cache_;
    std::map<Long64_t,std::vector<char>> blocks_;
    std::string rangeHeader_;
    bool failed_=false;
    using Handle=std::unique_ptr<CURL,decltype(&curl_easy_cleanup)>;
    Handle curl_{curl_easy_init(),curl_easy_cleanup};

    static size_t body(char* data,size_t size,size_t count,void* ctx){
        auto* self=static_cast<RangeFile*>(ctx); const auto n=size*count;
        if(n>static_cast<size_t>(block)-self->cache_.size())return 0;
        self->cache_.insert(self->cache_.end(),data,data+n);return n;
    }
    static size_t header(char* data,size_t size,size_t count,void* ctx){
        const auto n=size*count; auto* self=static_cast<RangeFile*>(ctx);
        std::string h(data,n);
        if(h.rfind("HTTP/",0)==0)self->rangeHeader_.clear();
        constexpr char field[]="content-range:";
        std::string low=h; std::transform(low.begin(),low.end(),low.begin(),[](unsigned char c){return static_cast<char>(std::tolower(c));});
        if(low.rfind(field,0)==0){
            auto first=h.find_first_not_of(" \t",sizeof(field)-1);
            auto last=h.find_last_not_of("\r\n \t");
            self->rangeHeader_=first==std::string::npos?"":h.substr(first,last-first+1);
        }
        return n;
    }
    bool fetch(Long64_t start){
        if(failed_||!curl_||start<0||start>=size_)return false;
        auto retained=blocks_.find(start);
        if(retained!=blocks_.end()){cache_=retained->second;begin_=start;return true;}
        auto finish=std::min(start+block,size_)-1;
        auto expected=finish-start+1;
        if(fetched_+expected>byteBudget){std::cerr<<"HTTPS byte budget exhausted\n";failed_=true;return false;}
        cache_.clear();rangeHeader_.clear(); begin_=-1;
        auto range=std::to_string(start)+"-"+std::to_string(finish);
        auto* h=curl_.get();
        curl_easy_setopt(h,CURLOPT_URL,url_.c_str());
        curl_easy_setopt(h,CURLOPT_RANGE,range.c_str());
        curl_easy_setopt(h,CURLOPT_FOLLOWLOCATION,1L);
        curl_easy_setopt(h,CURLOPT_PROTOCOLS_STR,"https");
        curl_easy_setopt(h,CURLOPT_REDIR_PROTOCOLS_STR,"https");
        curl_easy_setopt(h,CURLOPT_CONNECTTIMEOUT,15L);
        curl_easy_setopt(h,CURLOPT_TIMEOUT,60L);
        curl_easy_setopt(h,CURLOPT_FAILONERROR,1L);
        curl_easy_setopt(h,CURLOPT_WRITEFUNCTION,body);
        curl_easy_setopt(h,CURLOPT_WRITEDATA,this);
        curl_easy_setopt(h,CURLOPT_HEADERFUNCTION,header);
        curl_easy_setopt(h,CURLOPT_HEADERDATA,this);
        auto rc=curl_easy_perform(h);long status=0;curl_easy_getinfo(h,CURLINFO_RESPONSE_CODE,&status);
        fetched_+=static_cast<Long64_t>(cache_.size());
        const auto contentRange="bytes "+range+"/"+std::to_string(size_);
        if(rc!=CURLE_OK||status!=206||cache_.size()!=static_cast<size_t>(expected)||rangeHeader_!=contentRange){
            std::cerr<<"HTTPS range failed rc="<<rc<<" status="<<status<<" start="<<start<<" bytes="<<cache_.size()<<'\n';failed_=true;return false;
        }
        blocks_.emplace(start,cache_);begin_=start;return true;
    }
protected:
    Int_t SysClose(Int_t) override {return 0;}
    Int_t SysRead(Int_t,void* dst,Int_t n) override {
        if(n<0||cursor_<0||n>size_-cursor_) {errno=EIO;return -1;}
        auto* out=static_cast<char*>(dst); Int_t copied=0;
        while(copied<n){
            auto start=(cursor_/block)*block;
            if(begin_!=start&&!fetch(start)){errno=EIO;return -1;}
            auto offset=static_cast<size_t>(cursor_-begin_);
            auto take=std::min<size_t>(n-copied,cache_.size()-offset);
            if(take==0){errno=EIO;return -1;}
            std::memcpy(out+copied,cache_.data()+offset,take);
            cursor_+=take;copied+=static_cast<Int_t>(take);
        }
        return copied;
    }
    Long64_t SysSeek(Int_t,Long64_t off,Int_t whence) override{
        auto p=whence==SEEK_SET?off:whence==SEEK_CUR?cursor_+off:size_+off;
        if(p<0||p>size_){errno=EINVAL;return -1;}cursor_=p;return p;
    }
    Int_t SysStat(Int_t,Long_t* id,Long64_t* size,Long_t* flags,Long_t* modtime) override{
        *id=0;*size=size_;*flags=0;*modtime=0;return 0;
    }
public:
    RangeFile(std::string url,Long64_t bytes):TFile(url.c_str(),"WEB"),url_(std::move(url)),size_(bytes){
        if(!curl_||url_.rfind("https://opendata.cern.ch/eos/opendata/",0)!=0||size_<=0){MakeZombie();return;}
        fD=-2;char magic[4];Seek(0);
        if(ReadBuffer(magic,4)||std::memcmp(magic,"root",4)!=0){MakeZombie();return;}
        Init(kFALSE);
    }
    ~RangeFile() override {Close();}
    Long64_t GetSize() const override{return size_;}
    Long64_t transferred()const{return fetched_;}
    bool failed()const{return failed_;}
};
#endif
