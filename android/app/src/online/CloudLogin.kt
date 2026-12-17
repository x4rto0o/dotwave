package dev.ritm

import android.content.Context
import androidx.credentials.*
import androidx.credentials.exceptions.GetCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.GoogleAuthProvider

internal object CloudLogin {
    private fun client(c:Context):String? {
        val id=c.resources.getIdentifier("default_web_client_id","string",c.packageName)
        return if(id!=0) c.getString(id) else null
    }
    fun available(c:Context)=client(c)!=null
    fun logout(c:Context) { FirebaseAuth.getInstance().signOut() }
    fun start(c:MainActivity, success:(String,String?)->Unit, fail:(String)->Unit) {
        val id=client(c) ?: return fail("В Firebase не настроен Google")
        val request=GetCredentialRequest.Builder().addCredentialOption(
            GetSignInWithGoogleOption.Builder(id).build()).build()
        CredentialManager.create(c).getCredentialAsync(c,request,null,
            androidx.core.content.ContextCompat.getMainExecutor(c),
            object: CredentialManagerCallback<GetCredentialResponse,GetCredentialException>{
                override fun onError(e:GetCredentialException){fail("Вход через Google отменён или недоступен")}
                override fun onResult(result:GetCredentialResponse){
                    val token=runCatching { GoogleIdTokenCredential.createFrom(result.credential.data).idToken }
                        .getOrNull() ?: return fail("Не удалось подтвердить аккаунт Google")
                    FirebaseAuth.getInstance().signInWithCredential(GoogleAuthProvider.getCredential(token,null))
                        .addOnCompleteListener { task ->
                            val user=if(task.isSuccessful) task.result?.user else null
                            if(user==null) fail("Firebase не подтвердил вход")
                            else success(user.uid,user.displayName ?: user.email)
                        }
                }
            })
    }
}
