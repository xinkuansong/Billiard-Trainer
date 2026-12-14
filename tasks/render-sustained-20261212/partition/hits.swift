        guard let geo=old18?[.geometry],geo.contains("bedWorld"), let mark=programs["mark"] else {throw problem("missing bed geometry")}
        save(label+"-geometry",["code":geo,"writer":sheetMat.shaderModifiers?[.geometry] ?? "nil"])
        func recordHit(_ key:String,aligned:Bool) throws {
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            var wmods=sheetMat.shaderModifiers ?? [:]
            wmods[.geometry]=aligned ? geo:nil
            sheetMat.shaderModifiers=wmods
            var mods=old18 ?? [:]
            mods[.surface]=mark
            material.setValue(prop,forKey:"base17")
            material.shaderModifiers=mods
            SCNTransaction.commit()
            SCNTransaction.flush()
            _=try draw(true)
            _=try draw(true)
            let raw=try pixels()
            let data=try (raw as NSData).compressed(using:.zlib)
            try data.write(to:folder.appendingPathComponent(label+"-"+key+".deflate"),options:.atomic)
        }
        try recordHit("aligned",aligned:true)
        try recordHit("without",aligned:false)
